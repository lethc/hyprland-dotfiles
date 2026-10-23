-- Language preference parsing must accept only controlled variables and values.
local original_open,original_getenv=io.open,os.getenv
local path=os.tmpname()
local file=assert(original_open(path,'w'))
file:write('LANG=en_GB.UTF-8\nLC_MESSAGES=en_GB.UTF-8\nLANGUAGE=en_GB:en\nLC_ALL=\nHYPR_LANG_SEARCH="Search apps"\nPATH="bad"\nLANG="$(false)"\n')
file:close()
local applied={}
hl={env=function(k,v)applied[k]=v end}
os.getenv=function(key)if key=='XDG_STATE_HOME'then return '/test-state' end;return original_getenv(key)end
io.open=function(name,mode)
 assert(name=='/test-state/hypr-language/environment.conf')
 return original_open(path,mode)
end
local language=dofile('config/language.lua')
language.apply()
assert(applied.LANG=='en_GB.UTF-8' and applied.LC_MESSAGES=='en_GB.UTF-8')
assert(applied.LANGUAGE=='en_GB:en' and applied.LC_ALL=='' and not applied.PATH and applied.HYPR_LANG_SEARCH=='"Search apps"')
io.open=function()return nil end
language.apply()
io.open,os.getenv=original_open,original_getenv
os.remove(path)
print('PASS: shared language environment, variable whitelist, shell injection rejection and absent preference')
