// 把编译好的规则引擎（server/build/index.js，一份全局脚本）装进一个 vm，给测试和量数的工具用。
// 整份包在一个函数里再跑：直接当全局脚本跑，Node 的 vm 每查一个全局名字都要绕一道拦截，规则里到处是函数互相叫，
// 一条人生因此慢一倍多（12-22 量：40 条人生 10.0 秒对 4.3 秒，结果逐字相同）。
// 真服务器（goja）里它是全局脚本、加载完要冻一层，那一头由 server/test/arch.test.mjs 照原样跑，不走这儿。
import vm from "node:vm";

/** code：index.js 的全文。globals：引擎看得见的外头的东西。返回 G(名字)：取引擎里的函数、变量，写一句表达式也行 */
export function loadEngine(code, globals = { console, JSON, Math, Date }) {
  return vm.runInContext(`(function () {${code}\n;return function (name) { return eval(name); };\n})()`, vm.createContext({ ...globals }), { filename: "index.js" });
}
