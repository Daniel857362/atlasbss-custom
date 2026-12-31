const Selection = require("@s/library/features/multi_selection")
const Utils = require("@s/library/utils")
const CreateConfirm = require("@s/library/features/confirm")

-- One shared bulk-action button. Only a successful bulk reset creates undo
-- history; individual edits and external changes invalidate that snapshot.
return function(parent, id, choices, getValue, setValue, blacklist, label)
 const history = Selection.newHistory()
 const policy = Selection.policy(id)
 const resetLabel=label or (if policy=="none" then "Clear All" else "Reset All")
 local inside = false
 local row=Instance.new("Frame")
 row.BackgroundTransparency=1
 row.Size=UDim2.new(1,-8,0,20)
 row.Parent=parent
 local button=Instance.new("TextButton")
 button.Font=Enum.Font.GothamBold;button.TextSize=12
 button.TextColor3=Color3.fromRGB(220,220,220);button.BackgroundColor3=Utils.ObjectLightColor;button.BorderSizePixel=0
 button.Size=UDim2.new(1,0,1,0)
 Utils.AddCorner(button,4);button.Parent=row
 local resetConfirm,undoConfirm
 local function confirmations()
  resetConfirm=if policy=="confirm_all" then CreateConfirm("Reset All", "Allow all options, including consumable choices? Press again within 4 seconds.") else nil
  undoConfirm=if policy~="all" then CreateConfirm("Undo selection", "Restore the previous list, including any previously allowed consumables? Press again within 4 seconds.") else nil
 end
 local function render()
  button.Text=if history.Peek() then "Undo" else resetLabel
 end
 local function clear()
  history.Clear();confirmations();render()
 end
 local function write(value)
  inside=true
  local ok,err=pcall(setValue,value)
  inside=false
  if not ok then clear();error(err,0) end
  render()
 end
 local function commit(value)
  if Selection.equal(getValue(),value) then return false end
  -- Manual edits must leave Reset All available and never restore stale choices.
  clear()
  write(Selection.copy(value))
  return true
 end
 button.Activated:Connect(function()
  if history.Peek() then
   if undoConfirm and not undoConfirm() then return end
   local value=history.Undo()
   confirmations()
   if value then write(value) end
   return
  end
  local prior=getValue()
  local value=Selection.reset(id,choices(),blacklist,prior)
  if Selection.equal(prior,value) then return end
  if resetConfirm and not resetConfirm() then return end
  if history.Record(prior,value) then
   confirmations()
   write(Selection.copy(value))
  end
 end)
 clear()
 return {Row=row,Commit=commit,Clear=clear,External=function()if not inside then clear()end end}
end
