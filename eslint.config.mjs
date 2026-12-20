// 静态检查：只开能抓真 bug 的规则，不管格式和风格（缩进、引号、命名都不查，旧代码不重排）。
//   npm run lint
// 两块：
//   1) server/src/*.ts  Nakama 的全局脚本（没有 import / export，文件之间靠全局名字互相调，见 docs/adr/0002）。
//      「没用到的变量」「没定义的名字」在这种写法下全是误报，交给 tsc --strict；这里查逻辑上的错。
//   2) tools、web、server/test 下的 Node 脚本（.mjs / .js）：标准的 recommended，多查没定义的名字和没用到的变量。
import js from "@eslint/js";
import tseslint from "typescript-eslint";
import globals from "globals";

/** 两块都查的：写出来多半是笔误 */
const BUGS = {
  "no-cond-assign": ["error", "except-parens"], // 故意在条件里赋值的，多包一层括号
  "no-constant-binary-expression": "error",
  "no-constant-condition": ["error", { checkLoops: false }],
  "no-dupe-else-if": "error",
  "no-dupe-keys": "error",
  "no-duplicate-case": "error",
  "no-fallthrough": "error",
  "no-self-assign": "error",
  "no-self-compare": "error",
  "no-sparse-arrays": "error",
  "no-unreachable": "error",
  "no-unsafe-finally": "error",
  "no-unsafe-negation": "error",
  "no-loss-of-precision": "error",
  "use-isnan": "error",
  "valid-typeof": "error",
};

export default [
  { ignores: ["**/node_modules/**", "server/build/**", "build/**", "server/src/content.generated.ts", "client/**", "tools/art/**", "web/godot/**"] },
  {
    files: ["server/src/**/*.ts"],
    languageOptions: { parser: tseslint.parser, sourceType: "script" },
    plugins: { "@typescript-eslint": tseslint.plugin },
    rules: BUGS,
  },
  {
    files: ["tools/**/*.mjs", "web/**/*.mjs", "server/test/**/*.mjs", "eslint.config.mjs"],
    languageOptions: { sourceType: "module", ecmaVersion: 2024, globals: globals.node },
    rules: {
      ...js.configs.recommended.rules,
      ...BUGS,
      // 这两条是提醒，不是错：npm run lint 用 --max-warnings 把现有的条数钉住，只许少不许多
      "no-unused-vars": ["warn", { args: "none", caughtErrors: "none", varsIgnorePattern: "^_" }],
      "no-empty": ["warn", { allowEmptyCatch: true }],
    },
  },
  {
    files: ["web/**/*.js"],
    languageOptions: { sourceType: "script", ecmaVersion: 2022, globals: { ...globals.browser } },
    rules: { ...BUGS },
  },
];
