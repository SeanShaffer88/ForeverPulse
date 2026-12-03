const fs = require('node:fs');
const path = require('node:path');
const luaparse = require('luaparse');
const root = path.resolve(process.env.FOREVERPULSE_SOURCE || path.join(__dirname, '..'));
for (const name of ['Data.lua', 'Core.lua', 'UI.lua']) {
  luaparse.parse(fs.readFileSync(path.join(root, 'ForeverPulse', name), 'utf8'), {luaVersion: '5.1'});
  console.log(`Lua 5.1 grammar PASS: ${name}`);
}
const {lua, lauxlib, lualib, to_luastring, to_jsstring} = require('fengari');
const state = lauxlib.luaL_newstate();
lualib.luaL_openlibs(state);
lua.lua_newtable(state);
lua.lua_pushstring(state, to_luastring(path.join(root, 'ForeverPulse').replaceAll('\\', '/')));
lua.lua_rawseti(state, -2, 1);
lua.lua_setglobal(state, to_luastring('arg'));
const status = lauxlib.luaL_dofile(state, to_luastring(path.join(__dirname, 'regression.lua')));
if (status !== lua.LUA_OK) {
  console.error(to_jsstring(lua.lua_tostring(state, -1)));
  process.exitCode = 1;
}
lua.lua_close(state);
