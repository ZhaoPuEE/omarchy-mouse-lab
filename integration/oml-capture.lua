-- Remember Omarchy's resolved dispatchers while it installs user shortcuts.
local registry={}
function registry.token(combo)
  local bits={SUPER=8,CTRL=4,CONTROL=4,ALT=2,SHIFT=1}
  local mask,key=0,""
  for token in combo:upper():gmatch("[^+%s]+") do
    if bits[token] then mask=mask+bits[token] else key=token end
  end
  local code=tonumber(key:match("^CODE:(%d+)$"))
  if code and code>=10 and code<=19 then key=tostring((code-9)%10) end
  return mask..":"..key
end
function registry.install()
  local original=o.bind
  o.bind=function(...)
    local bind=hl.bind
    hl.bind=function(keys,dispatcher,options)
      local result=bind(keys,dispatcher,options)
      if type(keys)=="string" and not (options and options.non_consuming) then
        registry[registry.token(keys)]=dispatcher
      end
      return result
    end
    local ok,err=pcall(original,...)
    hl.bind=bind
    if not ok then error(err) end
  end
  return function() o.bind=original end
end
return registry
