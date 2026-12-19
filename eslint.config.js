// Lint catches real mistakes, not style (Prettier does style).
// The game files share one scope after the build, so names from other files are allowed (no-undef off).
import js from '@eslint/js';
import globals from 'globals';
export default [
  { ignores: ['dist/**', '.dev/**', 'node_modules/**', 'tools/**'] },
  {
    files: ['src/**/*.js'],
    languageOptions: { ecmaVersion: 2022, sourceType: 'module', globals: { ...globals.browser, THREE: 'readonly', CANNON: 'readonly', module: 'readonly' } },
    rules: { ...js.configs.recommended.rules, 'no-undef': 'off', 'no-unused-vars': 'off', 'no-empty': 'off', 'no-cond-assign': 'off', 'no-sparse-arrays': 'off' },
  },
  {
    files: ['scripts/**/*.mjs', 'tests/**/*.mjs', 'eslint.config.js'],
    languageOptions: { ecmaVersion: 2022, sourceType: 'module', globals: globals.node },
    rules: js.configs.recommended.rules,
  },
];
