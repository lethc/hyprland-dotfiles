-- Native matching is tested separately; these checks cover policy and effects.
local rules={}
hl={window_rule=function(spec) rules[#rules+1]=spec;return spec end}
package.path='./?.lua;'..package.path
local geometry=dofile('config/window_geometry.lua')
for _,effect in ipairs({'float','tile','fullscreen','maximize','fullscreen_state','center','move','size','monitor','workspace','pin','group','pseudo','scrolling_width','min_size','max_size','persistent_size','keep_aspect_ratio','no_max_size'}) do
 local match={class='test-'..effect};local spec={match=match,tag='user-tag',[effect]=false}
 local before=#rules;assert(geometry.window_rule(spec)==spec)
 assert(#rules==before+2 and spec.tag=='user-tag')
 local mirror=rules[#rules];assert(mirror.match==match)
 assert(geometry.has_explicit_placement({tags={mirror.tag..'*'}}))
 assert(geometry.has_explicit_placement({tags={mirror.tag}}))
end
for _,effect in ipairs({'rounding','opacity','border_color','no_shadow','no_blur','no_dim','animation','idle_inhibit','no_initial_focus','suppress_event','scroll_mouse','scroll_touchpad'}) do
 local before=#rules;geometry.window_rule({match={class='visual'},[effect]=true});assert(#rules==before+1,effect)
end
local before=#rules;geometry.window_rule({match={float=false,fullscreen=true},rounding=0});assert(#rules==before+1,'Match keys are not effects')
geometry.window_rule({match={class='disabled'},size={100,100},enabled=false});assert(rules[#rules].enabled==false)
assert(not geometry.has_explicit_placement({tags={'user-tag','geometry-explicit-999*'}}))
print('PASS: placement effects (including false), appearance-only rules, original tags, native mirror selectors and disabled rules')
