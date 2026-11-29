-- The binding scrub cases (docs/errors/scrub-vectors.json on the server).
local Scrub = require('ravensight.scrub')
local json = require('ravensight.json')

local f = assert(io.open('spec/scrub-vectors.json', 'rb'))
local vectors = json.decode(f:read('*a'))
f:close()

--- Length in UTF-16 code units, as the server counts the timing input.
local function utf16Length(s)
  local n = 0
  for k = 1, #s do
    local b = s:byte(k)
    if b < 0x80 or b >= 0xC0 then n = n + (b >= 0xF0 and 2 or 1) end
  end
  return n
end

local tests = {}
tests[#tests + 1] = { 'the vectors are scrub contract version 8, the full set', function()
  assert(vectors.version == 8, 'built to scrub contract version 8, file is ' .. tostring(vectors.version))
  assert(#vectors.cases == 128, 'the version 8 set has 128 cases, file has ' .. #vectors.cases)
  assert(#vectors.timing.cases == 50, 'the version 8 set has 50 timing cases, file has ' .. #vectors.timing.cases)
end }
for _, case in ipairs(vectors.cases) do
  tests[#tests + 1] = { 'scrub vector: ' .. case.name, function()
    local out = Scrub.scrub(case['in'])
    assert(out == case.out, 'expected ' .. case.out .. ', got ' .. out)
  end }
end
tests[#tests + 1] = { 'scrub is idempotent on every vector', function()
  for _, case in ipairs(vectors.cases) do
    assert(Scrub.scrub(case.out) == case.out, case.name)
    local once = Scrub.scrub(case['in'])
    assert(Scrub.scrub(once) == once, case.name)
  end
end }
for _, case in ipairs(vectors.timing.cases) do
  tests[#tests + 1] = { 'scrub timing: ' .. case.name, function()
    local times = math.ceil(vectors.timing.length / utf16Length(case['repeat']))
    local input = case.prefix .. string.rep(case['repeat'], times) .. case.suffix
    local started = os.clock()
    assert(type(Scrub.scrub(input)) == 'string')
    local ms = (os.clock() - started) * 1000
    assert(ms < vectors.timing.max_ms, string.format('%s took %.0f ms (limit %d)', case.name, ms, vectors.timing.max_ms))
  end }
end
tests[#tests + 1] = { 'scrub leaves non-strings and empty text alone', function()
  assert(Scrub.scrub(nil) == nil and Scrub.scrub(5) == 5 and Scrub.scrub('') == '')
end }
return tests
