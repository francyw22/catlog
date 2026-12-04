"""Restore reducible CFG regions, retaining a block lift on unsupported regions."""

import networkx as nx


class StructureError(Exception):
    pass


EXIT = -1


def cfg_for(fid, fn, all_lowered):
    low = all_lowered[fid]
    starts = {1}
    last = len(low)
    for pc, (code, flow) in low.items():
        if flow:
            if pc < last:
                starts.add(pc + 1)
            if isinstance(flow, tuple):
                starts.update(flow[1:2] if flow[0] == "jump" else flow[1:3])
    starts = sorted(starts)
    nodes = {}
    for i, a in enumerate(starts):
        z = starts[i + 1] - 1 if i + 1 < len(starts) else last
        code = []
        for pc in range(a, z + 1):
            code += low[pc][0]
        flow = low[z][1]
        if flow is None:
            flow = ("jump", z + 1 if z < last else EXIT)
        elif flow == "return":
            flow = ("return",)
        nodes[a] = [code, flow]

    def successors(flow):
        if flow[0] == "return":
            return [EXIT]
        if flow[0] == "jump":
            return [flow[1]]
        return [flow[1], flow[2]]

    def redirect(flow, old, new):
        if flow[0] == "return":
            return flow
        f = list(flow)
        for i in [1] if flow[0] == "jump" else [1, 2]:
            if f[i] == old:
                f[i] = new
        return tuple(f)

    entry = 1
    changed = True
    while changed:
        changed = False
        for n, (code, flow) in list(nodes.items()):
            if not code and flow[0] == "jump" and flow[1] != n:
                dest = flow[1]
                for k in nodes:
                    nodes[k][1] = redirect(nodes[k][1], n, dest)
                if entry == n:
                    entry = dest
                del nodes[n]
                changed = True
                break
    graph = nx.DiGraph()
    graph.add_node(EXIT)
    for n, (code, flow) in nodes.items():
        for succ in successors(flow):
            graph.add_edge(n, succ)
    reachable = nx.descendants(graph, entry) | {entry}
    nodes = {k: v for k, v in nodes.items() if k in reachable}
    graph = graph.subgraph(reachable).copy()
    return nodes, graph, entry


def structure(fid, fn, all_lowered):
    nodes, graph, entry = cfg_for(fid, fn, all_lowered)
    idom = nx.immediate_dominators(graph, entry)

    def dominates(a, b):
        while True:
            if a == b:
                return True
            if b not in idom or idom[b] == b:
                return False
            b = idom[b]

    loops = {}
    for u, v in graph.edges():
        if v != EXIT and dominates(v, u):
            natural = {v, u}
            todo = [u] if u != v else []
            while todo:
                n = todo.pop()
                for p in graph.predecessors(n):
                    if p not in natural:
                        natural.add(p)
                        todo.append(p)
            loops.setdefault(v, set()).update(natural)
    # Every node must reach the synthetic return for ordinary postdominance.
    reverse = graph.reverse(copy=True)
    if EXIT not in graph:
        raise StructureError("no return")
    pdom = nx.immediate_dominators(reverse, EXIT)

    def emit(cur, stop=None, stack=(), seen=None, initial=False):
        seen = set() if seen is None else seen
        output = []

        def add(lines, indent=0):
            output.extend("    " * indent + x for x in lines)

        while True:
            if cur == stop:
                return output
            if cur == EXIT:
                return output
            if stack:
                head, body, exit_nodes, exit_var = stack[-1]
                if cur == head and not initial:
                    output.append("continue")
                    return output
                if cur not in body:
                    if cur not in exit_nodes:
                        raise StructureError(f"multiple loop exits {cur}/{exit_nodes}")
                    if exit_var:
                        output.append(f"{exit_var} = {cur}")
                    output.append("break")
                    return output
            initial = False
            if cur in seen:
                raise StructureError(f"repeated region {cur}")
            if cur in loops and not (stack and stack[-1][0] == cur):
                body = loops[cur]
                exits = {
                    v
                    for u in body
                    for v in graph.successors(u)
                    if v not in body and v != EXIT
                }
                if not exits:
                    raise StructureError("endless loop")
                exit_var = f"loop_exit_{cur}" if len(exits) > 1 else None
                if exit_var:
                    add([f"local {exit_var}"])
                add(["while true do"])
                add(
                    emit(
                        cur, None, stack + ((cur, body, exits, exit_var),), set(), True
                    ),
                    1,
                )
                add(["end"])
                seen.update(body)
                if len(exits) == 1:
                    cur = next(iter(exits))
                    continue
                join = next(iter(exits))
                for exit_node in exits:
                    ancestors = set()
                    q = exit_node
                    while True:
                        ancestors.add(q)
                        if q == EXIT or pdom.get(q, q) == q:
                            break
                        q = pdom[q]
                    while join not in ancestors:
                        join = pdom.get(join, EXIT)
                for n, exit_node in enumerate(sorted(exits)):
                    add(
                        [
                            ("if" if n == 0 else "elseif")
                            + f" {exit_var} == {exit_node} then"
                        ]
                    )
                    add(emit(exit_node, join, stack, set(seen)), 1)
                add(["end"])
                cur = join
                continue
            seen.add(cur)
            if cur not in nodes:
                raise StructureError(f"missing node {cur}")
            code, flow = nodes[cur]
            add(code)
            if flow[0] == "return":
                return output
            if flow[0] == "jump":
                cur = flow[1]
                continue
            cond, yes, no, *yes_code = flow
            join = pdom.get(cur, EXIT)
            if join == cur:
                raise StructureError("self postdominator")
            if yes == no:
                if yes_code:
                    raise StructureError("conditional edge assignment")
                cur = yes
                continue
            add([f"if {cond} then"])
            if yes_code:
                add(yes_code[0], 1)
            add(emit(yes, join, stack, set(seen)), 1)
            add(["else"])
            add(emit(no, join, stack, set(seen)), 1)
            add(["end"])
            cur = join
        return output

    return emit(entry)


def render(functions, entry, all_lowered, header, original):
    output = [
        header.replace("recovered_source.lua", "structured_source.luau").replace(
            "-- Numbered blocks preserve control flow; r[n] are the recovered logical registers.",
            "-- Reducible regions are restored to if/while; continue requires Luau.\n-- r[n] are logical registers, not original author-assigned local names.",
        )
    ]
    fallback = []

    for fid, fn in functions.items():
        try:
            body = structure(fid, fn, all_lowered)
        except Exception as e:
            fallback.append(fid)
            a = original.index(f"functions[{fid}] = function(u, ...)")
            b = (
                original.index(f"\n-- function {fid + 1:02d}", a)
                if fid < max(functions)
                else original.index("\nreturn functions[", a)
            )
            output.append(original[a:b])
            continue
        output.append(f"\n-- function {fid:02d}\nfunctions[{fid}] = function(u, ...)")
        output.append(
            "    local arguments = pack_values(...)\n    local r, top = {}, 0"
        )
        if fn["params"]:
            output.append(
                f"    for i = 1, {fn['params']} do r[i - 1] = arguments[i] end"
            )
        output.append(
            f"    local varargs = {{n = math.max(0, arguments.n - {fn['params']})}}\n    for i = 1, varargs.n do varargs[i] = arguments[i + {fn['params']}] end"
        )
        output.extend("    " + line for line in body)
        output.append("end")
    output.append(f"\nreturn functions[{entry}]({{}}, ...)\n")
    return "\n".join(output), fallback
