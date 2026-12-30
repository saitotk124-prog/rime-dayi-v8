-- lua/dayi_ms.lua
-- Replicates Microsoft / Dayi V-8.0 IME behavior in RIME Weasel.
-- Selection keys:
--   0: Space or keep typing next code (also Shift+\ '|' or Shift+= '+')
--   1..5: '  [  ]  -  \
--   6..9: "  {  }  _   (Shift + ' [ ] -)
-- Punctuation when not composing:
--   1) Quick single-key: ' -> ，  [ -> 。  ] -> ？  - -> 、  \ -> ；  ` -> ：
--   2) '=' prefix + ASCII symbol -> full-width form (=, -> ，  =. -> 。  =; -> ； ...)
--   3) Two-code punctuation via dayi_punct.dict.yaml (,m .m dm gm jm lm mm rm tm)

local kRejected = 0
local kAccepted = 1
local kNoop = 2

local PAGE_SIZE = 10

local ROOT_STR = "0123456789/.,;abcdefghijklmnopqrstuvwxyz"
local ROOT_KEYS = {}
for i = 1, #ROOT_STR do
  local c = ROOT_STR:sub(i, i)
  ROOT_KEYS[string.byte(c)] = c
end

local SELECT_KEYS = {
  [0x27] = 1, -- '
  [0x5b] = 2, -- [
  [0x5d] = 3, -- ]
  [0x2d] = 4, -- -
  [0x5c] = 5, -- \
  [0x22] = 6, -- " (Shift+')
  [0x7b] = 7, -- { (Shift+[)
  [0x7d] = 8, -- } (Shift+])
  [0x5f] = 9, -- _ (Shift+-)
  [0x7c] = 0, -- | (Shift+\)
  [0x2b] = 0, -- + (Shift+=)
}

local QUICK_PUNCT = {
  [0x27] = "，", -- '
  [0x5b] = "。", -- [
  [0x5d] = "？", -- ]
  [0x2d] = "、", -- -
  [0x5c] = "；", -- \
  [0x60] = "：", -- `
}

local NAV_KEYS = {
  [0xff51] = true, -- Left
  [0xff52] = true, -- Up
  [0xff53] = true, -- Right
  [0xff54] = true, -- Down
  [0xff55] = true, -- Page_Up
  [0xff56] = true, -- Page_Down
  [0xff50] = true, -- Home
  [0xff57] = true, -- End
}

local function utf8_from_cp(cp)
  if utf8 and utf8.char then
    return utf8.char(cp)
  end
  if cp < 0x80 then
    return string.char(cp)
  elseif cp < 0x800 then
    return string.char(
      0xc0 + math.floor(cp / 0x40),
      0x80 + (cp % 0x40)
    )
  else
    return string.char(
      0xe0 + math.floor(cp / 0x1000),
      0x80 + (math.floor(cp / 0x40) % 0x40),
      0x80 + (cp % 0x40)
    )
  end
end

local function to_fullwidth(code)
  if code == 0x20 then
    return "　"
  elseif code == 0x2e then
    return "。"
  elseif code >= 0x21 and code <= 0x7e then
    return utf8_from_cp(0xff00 + code - 0x20)
  end
  return nil
end

local function is_modifier(code)
  return code >= 0xffe1 and code <= 0xffee
end

local function get_menu_info(ctx)
  local comp = ctx.composition
  if not comp or comp:empty() then
    return nil, 0, 0
  end
  local seg = comp:back()
  if not seg or not seg.menu then
    return nil, 0, 0
  end
  local menu = seg.menu
  local selected = seg.selected_index or 0
  local page_start = math.floor(selected / PAGE_SIZE) * PAGE_SIZE
  menu:prepare(page_start + PAGE_SIZE + 1)
  local count = menu:candidate_count()
  return seg, count, page_start
end

local function commit_index(ctx, idx)
  ctx:select(idx)
  if ctx:is_composing() then
    ctx:commit()
  end
end

local function commit_current(ctx)
  ctx:confirm_current_selection()
  if ctx:is_composing() then
    ctx:commit()
  end
end

local M = {}

function M.init(env)
  env.selecting = false
  env.eq_prefix = false
  local cfg = env.engine.schema.config
  local max_len = cfg:get_int("speller/max_code_length")
  env.max_code_length = (max_len and max_len > 0) and max_len or 4
end

function M.fini(env)
  env.selecting = false
  env.eq_prefix = false
end

function M.func(key, env)
  if key:release() then
    return kNoop
  end

  local ctx = env.engine.context
  if ctx:get_option("ascii_mode") then
    env.selecting = false
    env.eq_prefix = false
    return kNoop
  end

  if key:ctrl() or key:alt() or key:super() then
    return kNoop
  end

  local code = key.keycode
  if is_modifier(code) then
    return kNoop
  end

  -- Method (2): '=' full-width symbol prefix mode
  if env.eq_prefix then
    env.eq_prefix = false
    if code == 0xff1b or code == 0xff08 then -- Esc / BackSpace cancels prefix
      return kAccepted
    end
    local fw = to_fullwidth(code)
    if fw then
      env.engine:commit_text(fw)
      return kAccepted
    end
    return kNoop
  end

  -- Not composing
  if not ctx:is_composing() then
    env.selecting = false
    if code == 0x3d and not key:shift() then -- '=' starts full-width symbol prefix
      env.eq_prefix = true
      return kAccepted
    end
    if QUICK_PUNCT[code] and not key:shift() then
      env.engine:commit_text(QUICK_PUNCT[code])
      return kAccepted
    end
    return kNoop
  end

  -- Composing (or selecting after Space)
  local seg, count, page_start = get_menu_info(ctx)

  -- Esc: always clear composition
  if code == 0xff1b then
    env.selecting = false
    ctx:clear()
    return kAccepted
  end

  -- BackSpace: exit selecting mode and delete last root
  if code == 0xff08 then
    env.selecting = false
    ctx:pop_input(1)
    return kAccepted
  end

  -- Space:
  --   0 candidates -> clear (never commit raw roots)
  --   1 candidate or already selecting -> commit highlighted candidate
  --   >1 candidates and not yet selecting -> enter selecting mode
  if code == 0x20 then
    if count == 0 then
      env.selecting = false
      ctx:clear()
      return kAccepted
    elseif count == 1 or env.selecting then
      env.selecting = false
      commit_current(ctx)
      return kAccepted
    else
      env.selecting = true
      return kAccepted
    end
  end

  -- Enter: commit highlighted candidate if valid, else clear (never commit raw roots)
  if code == 0xff0d or code == 0xff8d then
    env.selecting = false
    if count > 0 then
      commit_current(ctx)
    else
      ctx:clear()
    end
    return kAccepted
  end

  -- Selection keys: ' [ ] - \ " { } _ | +
  local sel_offset = SELECT_KEYS[code]
  if sel_offset ~= nil then
    if count > 0 then
      local target = page_start + sel_offset
      if target < count then
        env.selecting = false
        commit_index(ctx, target)
      end
    end
    return kAccepted
  end

  -- Paging / navigation keys
  if NAV_KEYS[code] then
    return kNoop
  end

  -- '=' while composing/selecting: page down
  if code == 0x3d and not key:shift() then
    if seg and count > PAGE_SIZE then
      local next_start = page_start + PAGE_SIZE
      if next_start >= count then
        next_start = 0
      end
      seg.selected_index = next_start
    end
    return kAccepted
  end

  -- Root keys (0-9 / . , ; a-z without Shift)
  local root = ROOT_KEYS[code]
  if root and not key:shift() then
    if env.selecting then
      -- Candidate #0 needs no selection: typing next root auto-commits #0 and starts new code
      env.selecting = false
      if count > 0 then
        commit_current(ctx)
      else
        ctx:clear()
      end
      ctx:push_input(root)
      return kAccepted
    end
    if #ctx.input >= env.max_code_length then
      if count > 0 then
        commit_current(ctx)
        ctx:push_input(root)
      end
      -- If invalid at max length, swallow so raw roots are never committed
      return kAccepted
    end
    return kNoop
  end

  -- Any other printable key while in selecting mode: auto-commit #0 and let key proceed
  if env.selecting and count > 0 then
    env.selecting = false
    commit_current(ctx)
    if code == 0x3d and not key:shift() then
      env.eq_prefix = true
      return kAccepted
    end
    if QUICK_PUNCT[code] and not key:shift() then
      env.engine:commit_text(QUICK_PUNCT[code])
      return kAccepted
    end
    return kNoop
  end

  -- Swallow unexpected keys while composing to prevent raw root leakage
  return kAccepted
end

return M
