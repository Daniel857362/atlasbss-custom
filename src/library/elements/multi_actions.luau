const Selection = require("@s/library/features/multi_selection")
const Utils = require("@s/library/utils")
const CreateConfirm = require("@s/library/features/confirm")

-- Shared toolbar for dropdown and custom checklist modals. Undo is one local
-- selection operation; profile changes or closing the dropdown clear history.
return function(parent, id, choices, getValue, setValue, blacklist, label)
 const history = Selection.newHistory()
 const policy = Selection.policy(id)
 local inside = false
 local row=Instance.new("Frame")
 row.BackgroundTransparency=1
 row.Size=UDim2.new(1,-8,0,20)
 row.Parent=parent
 local function button(text,x)
  local b=Instance.new("TextButton")
  b.Text=text;b.Font=Enum.Font.GothamBold;b.TextSize=12
  b.TextColor3=Color3.fromRGB(220,220,220);b.BackgroundColor3=Utils.ObjectLightColor;b.BorderSizePixel=0
  b.Size=UDim2.new(0.5,-2,1,0);b.Position=UDim2.new(x,if x==0 then 0 else 2,0,0)
  Utils.AddCorner(b,4);b.Parent=row
  return b
 end
 const reset=button(label or (if policy=="none" then "Clear All" else "Reset All"),0)
 const undo=button("Undo",0.5)
 local resetConfirm,undoConfirm
 local function confirmations()
  resetConfirm=if policy=="confirm_all" then CreateConfirm("Reset All", "Allow all options, including consumable choices? Press again within 4 seconds.") else nil
  undoConfirm=if policy~="all" then CreateConfirm("Undo selection", "Restore the previous list, including any previously allowed consumables? Press again within 4 seconds.") else nil
 end
 local function render()
  local active=history.Peek()~=nil
  undo.Active=active;undo.AutoButtonColor=active;undo.TextTransparency=if active then 0 else 0.5
 end
 local function write(value)
  inside=true
  local ok,err=pcall(setValue,value)
  inside=false
  if not ok then history.Clear();render();error(err,0) end
  render()
 end
 local function commit(value)
  local prior=getValue()
  if not history.Record(prior,value) then return false end
  confirmations()
  write(Selection.copy(value))
  return true
 end
 local function clear()
  history.Clear();confirmations();render()
 end
 reset.Activated:Connect(function()
  local value=Selection.reset(id,choices(),blacklist,getValue())
  if Selection.equal(getValue(),value) then return end
  if resetConfirm and not resetConfirm() then return end
  commit(value)
 end)
 undo.Activated:Connect(function()
  if not history.Peek() then return end
  if undoConfirm and not undoConfirm() then return end
  local value=history.Undo()
  confirmations()
  if value then write(value) end
 end)
 clear()
 return {Row=row,Commit=commit,Clear=clear,External=function()if not inside then clear()end end}
end