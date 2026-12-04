local serde = require('@lune/serde')
local stellar = require('../../core/io/stellar')
local url = 'https://trystellar.wtf/api/submit'
local sent = 0
local opts = {Url=url, Method='POST', Body=serde.encode('json', {
    content='[ud] 0001 pass\n[dtc] 0002 fail\nloser you failed 1 checks\n  [dtc] 0002 fail\n50.0% unc',
    unc='50.0% unc',passed=1,failed=1,total=2,
}), Headers={Authorization='must-not-be-forwarded'}}
local function net()
    return {request=function(req)
        sent += 1
        assert(req.url == url and req.method == 'POST')
        assert(req.headers['Content-Type'] == 'application/json' and req.headers.Authorization == nil)
        local p = serde.decode('json', req.body)
        assert(p.content == '[ud] 0001 pass\n[dtc] 0002 fail\nloser you failed 1 checks\n50.0% unc')
        assert(p.passed == 1 and p.failed == 1 and p.total == 2)
        return {statusCode=200, body='{"url":"https://trystellar.wtf/results/test.lua"}'}
    end}
end
assert(not stellar.submit(opts, false, net).Success and sent == 0)
assert(stellar.submit({Url='https://trystellar.wtf.evil.example/api/submit', Method='POST'}, true, net) == nil)
assert(stellar.submit({Url=url, Method='GET'}, true, net) == nil)
assert(not stellar.submit({Url=url, Method='POST', Body='not json'}, true, net).Success and sent == 0)
local result = stellar.submit(opts, true, net)
assert(result.Success and result.StatusCode == 200 and sent == 1)
assert(serde.decode('json', result.Body).url == 'https://trystellar.wtf/results/test.lua')
assert(not stellar.submit(opts, true, function() return {request=function() error('network offline') end} end).Success)
assert(not stellar.submit(opts, true, function() return {request=function() return {statusCode=500,body='oops'} end} end).Success)
print('stellar transport regression passed')
