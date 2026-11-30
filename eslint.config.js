const js = require("@eslint/js");
const globals = require("globals");

module.exports = [
  {
    ignores: ["node_modules/**", "coverage/**", "backup/**"],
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
  // Frontend files: Browser environment
  {
    files: ["frontend/**/*.js"],
    languageOptions: {
      globals: {
        ...globals.browser,

        // Shared functions from main.js
        apiFetch: "readonly",
        escapeHTML: "readonly",
        formatStatusBadge: "readonly",
        icon: "readonly",
        showMessage: "readonly",
        renderUserSummary: "readonly",
      },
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
