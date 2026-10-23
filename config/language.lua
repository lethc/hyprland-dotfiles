-- Read literal language data; never evaluate the generated shell environment.
local language = {}
function language.apply()
    local root = os.getenv('XDG_STATE_HOME') or ((os.getenv('HOME') or '') .. '/.local/state')
    local file = io.open(root .. '/hypr-language/environment.conf', 'r')
    if not file then return end
    local allowed = {LANG=true, LC_MESSAGES=true, LANGUAGE=true, LC_ALL=true}
    for line in file:lines() do
        local key,value = line:match('^([A-Z_]+)=(.*)$')
        if key and allowed[key] and value:match('^[%w_%.:%-]*$') then
            hl.env(key,value)
        elseif key and key:match('^HYPR_LANG_[A-Z_]+$') and value:match([[^"[^"$`\]*"$]]) then
            -- Rofi parses env() values as Rasi: preserve the surrounding quotes.
            hl.env(key,value)
        end
    end
    file:close()
end
return language
