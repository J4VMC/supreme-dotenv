# supreme-dotenv-mode

[](https://www.gnu.org/licenses/gpl-3.0)

A major mode for editing `.env` files in Emacs.

This package provides `supreme-dotenv-mode`, a dedicated major mode for editing `.env` files, which are commonly used to store environment variables in development projects.

## ✨ Features

### Syntax Highlighting

- Variable assignments (supports both `KEY=VALUE` and `KEY:VALUE`)
- `export` statements
- Comments (lines starting with `#`)
- Quoted strings (both single and double quotes)
- Variable interpolation (like `$VAR` or `${VAR}`) inside double-quoted strings
- Command substitutions (like `$(command)`)
- Variable names with dots (e.g., `logging.level=debug`)
- Multi-line values (using `\` at the end of a line)

### Error Detection

- Highlights **unquoted values that contain spaces**, which are a common source of errors. This is configurable and can be turned off.

### Navigation

- **Imenu support** for quickly jumping to specific variable definitions in the file.

---

## 🚀 Installation

The recommended installation is with Elpaca and use-package.

```elisp
(use-package supreme-dotenv
  :ensure (:host github :repo "J4VMC/supreme-dotenv"))
```

---

## 💻 Usage

The mode is automatically activated when you open any file that matches the `.env` pattern, including extensions like `.env.local`, `.env.production`, etc.

You can also manually activate it at any time by running `M-x supreme-dotenv-mode`.

---

## 🔧 Customization

You can customize the mode's behavior via the Emacs customize interface (`M-x customize-group RET supreme-dotenv RET`) or by setting these variables in your init file:

- `supreme-dotenv-comment-column`

  - **Description**: The column to use for comment alignment. This is used by commands like `comment-dwim`.
  - **Default**: `comment-column`

- `supreme-dotenv-highlight-syntax-errors`

  - **Description**: Toggles highlighting of potential syntax errors.
  - **Default**: `t`
  - When non-`nil`, unquoted values containing spaces will be highlighted with a warning face (exceptions are made for values that look like paths).

---

## ❤️ Inspiration

This package was inspired by the great work on [preetpalS/emacs-dotenv-mode](https://github.com/preetpalS/emacs-dotenv-mode).

---

## ⚖️ License

This program is free software: you can redistribute it and/or modify it under the terms of the **GNU General Public License as published by the Free Software Foundation, either version 3 of the License, or (at your option) any later version.**

This program is distributed in the hope that it will be useful, but WITHOUT ANY WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the GNU General Public License for more details.

You should have received a copy of the GNU General Public License along with this program. If not, see [https://www.gnu.org/licenses/](https://www.gnu.org/licenses/).
