const fs = require('node:fs');
const path = require('node:path');
const {spawnSync} = require('node:child_process');
const luaparse = require('luaparse');
const root = path.resolve(process.env.FOREVERPULSE_SOURCE || path.join(__dirname, '..'));
const addon = path.join(root, 'ForeverPulse');
const loadOrder = fs.readFileSync(path.join(addon, 'ForeverPulse.toc'), 'utf8').split(/\r?\n/)
  .map(line => line.trim()).filter(line => line && !line.startsWith('#') && line.endsWith('.lua'));
for (const name of loadOrder) {
  luaparse.parse(fs.readFileSync(path.join(addon, name), 'utf8'), {luaVersion: '5.1'});
  console.log(`Lua 5.1 grammar PASS: ${name}`);
}
const {lua, lauxlib, lualib, to_luastring, to_jsstring} = require('fengari');
// Shared inert cross-runtime cases exercise Lua and browser cadence summaries.
const cadenceFixtures = JSON.parse(fs.readFileSync(path.join(__dirname, 'fixtures', 'offline', 'cadence-v2.json'), 'utf8'));
function pushFixture(state, value) {
  if (value === null) lua.lua_pushnil(state);
  else if (typeof value === 'number') lua.lua_pushnumber(state, value);
  else if (typeof value === 'boolean') lua.lua_pushboolean(state, value);
  else if (typeof value === 'string') lua.lua_pushstring(state, to_luastring(value));
  else if (Array.isArray(value)) {
    lua.lua_newtable(state);
    value.forEach((item, index) => { pushFixture(state, item); lua.lua_rawseti(state, -2, index + 1); });
  } else if (value && typeof value === 'object') {
    lua.lua_newtable(state);
    for (const [key, item] of Object.entries(value)) {
      pushFixture(state, item); lua.lua_setfield(state, -2, to_luastring(key));
    }
  } else throw new TypeError('Unsupported inert fixture value');
}
for (const suite of ['regression.lua', 'core-analysis.lua', 'ui-analysis.lua', 'ui-presentation.lua']) {
  const state = lauxlib.luaL_newstate();
  lualib.luaL_openlibs(state);
  // Fengari runs Lua 5.3; the target Lua 5.1 runtime provides this global.
  const compatibility = lauxlib.luaL_dostring(state, to_luastring("unpack = table.unpack"));
  if (compatibility !== lua.LUA_OK) throw new Error("Cannot initialize Lua 5.1 unpack compatibility");
  pushFixture(state, cadenceFixtures);
  lua.lua_setglobal(state, to_luastring('CADENCE_FIXTURES'));
  lua.lua_newtable(state);
  for (const [index, value] of [addon, path.join(__dirname, 'fixtures')].entries()) {
    lua.lua_pushstring(state, to_luastring(value.replaceAll('\\', '/')));
    lua.lua_rawseti(state, -2, index + 1);
  }
  lua.lua_setglobal(state, to_luastring('arg'));
  const status = lauxlib.luaL_dofile(state, to_luastring(path.join(__dirname, suite)));
  if (status !== lua.LUA_OK) {
    console.error(`${suite}: ${to_jsstring(lua.lua_tostring(state, -1))}`);
    process.exitCode = 1;
  }
  lua.lua_close(state);
}
const offline = spawnSync(process.execPath, [path.join(__dirname, 'offline', 'run.cjs')], {stdio: 'inherit', env: process.env});
if (offline.error) { console.error(offline.error.message); process.exitCode = 1; }
else if (offline.status !== 0) process.exitCode = offline.status || 1;
