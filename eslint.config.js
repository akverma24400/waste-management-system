
const js = require("@eslint/js");
const globals = require("globals");

module.exports = [
  {
    ignores: [
      "node_modules/**",
      "coverage/**",
      "backup/**",
    ],
  },

  js.configs.recommended,

  // Backend and test files: Node.js environment
  {
    files: ["backend/**/*.js"],
    languageOptions: {
      globals: globals.node,
    },
  },

  // Frontend files: Browser environment
  {
    files: ["frontend/**/*.js"],
    languageOptions: {
      globals: globals.browser,
    },
  },

  // ESLint configuration itself
  {
    files: ["eslint.config.js"],
    languageOptions: {
      globals: globals.node,
    },
  },
];
