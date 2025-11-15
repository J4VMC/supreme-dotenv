;;; supreme-dotenv.el --- Major mode for .env files -*- lexical-binding: t; -*-

;; Copyright (C) 2025 Javier Miranda

;; Author: Javier Miranda
;; URL: https://github.com/J4VM/emacs-dotenv-plus-mode
;; Version: 1.0.0
;; Package-Requires: ((emacs "25.1"))
;; Keywords: languages, convenience
;; SPDX-License-Identifier: GPL-3.0-or-later

;; This file is part of GNU Emacs.

;; This program is free software: you can redistribute it and/or modify
;; it under the terms of the GNU General Public License as published by
;; the Free Software Foundation, either version 3 of the License, or
;; (at your option) any later version.

;; This program is distributed in a hope that it will be useful,
;; but WITHOUT ANY WARRANTY; without even the implied warranty of
;; MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
;; GNU General Public License for more details.

;; You should have received a copy of the GNU General Public License
;; along with this program.  If not, see <https://www.gnu.org/licenses/>.

;;; Commentary:

;; This package provides a major mode for editing .env files, which are
;; commonly used to store environment variables in development projects.
;;
;; Features:
;;
;; - Syntax highlighting for:
;;   * Variable assignments (KEY=VALUE or KEY:VALUE)
;;   * Export statements
;;   * Comments (lines starting with #)
;;   * Quoted strings (single and double quotes)
;;   * Variable interpolation ($VAR, ${VAR}) inside double-quoted strings
;;   * Command substitutions ($(command))
;;   * Variable names with dots (e.g., logging.level=debug)
;;   * Multi-line values (using \ at line end)
;;
;; - Error detection:
;;   * Unquoted values containing spaces (configurable)
;;
;; - Navigation:
;;   * Imenu support for jumping to variable definitions
;;
;; Usage:
;;
;; The mode is automatically activated for files matching .env patterns.
;; You can also manually activate it with M-x supreme-dotenv-mode.
;;
;; Customization:
;;
;; - `supreme-dotenv-comment-column': Column for comment alignment
;; - `supreme-dotenv-highlight-syntax-errors': Toggle error highlighting

;;; Code:

(require 'prog-mode)
(require 'rx)

;;; Customization

(defgroup supreme-dotenv nil
  "Major mode for editing .env files."
  :group 'languages
  :prefix "supreme-dotenv-"
  :link '(url-link :tag "GitHub" "https://github.com/J4VMC/emacs-dotenv-plus-mode"))

(defcustom supreme-dotenv-comment-column comment-column
  "Column to use for comment alignment in dotenv buffers.
This is used by commands like `comment-dwim'."
  :type 'integer
  :safe #'integerp
  :group 'supreme-dotenv)

(defcustom supreme-dotenv-highlight-syntax-errors t
  "Whether to highlight potential syntax errors in .env files.

When non-nil, unquoted values containing spaces will be highlighted
with a warning face, except for values that appear to be paths
(containing `:' or `/')."
  :type 'boolean
  :safe #'booleanp
  :group 'supreme-dotenv)

;;; Syntax Table

(defvar supreme-dotenv-mode-syntax-table
  (let ((table (make-syntax-table)))
    ;; String delimiters
    (modify-syntax-entry ?' "\"" table)
    (modify-syntax-entry ?\" "\"" table)
    ;; Comment syntax
    (modify-syntax-entry ?# "<" table)  ; Comment start
    (modify-syntax-entry ?\n ">b" table) ; Comment end, 'b' flag for backslash-newline
    ;; Word constituents (for variable names)
    (modify-syntax-entry ?_ "_" table)
    (modify-syntax-entry ?. "_" table)
    ;; Escape character
    (modify-syntax-entry ?\\ "\\" table)
    ;; Expression prefix (for $-substitutions)
    (modify-syntax-entry ?$ "'" table)
    table)
  "Syntax table used in `supreme-dotenv-mode'.")

;;; Font Lock

(defconst supreme-dotenv-mode--variable-name-regexp
  "[a-zA-Z_][a-zA-Z0-9_.]*"
  "Regular expression matching a valid .env variable name.")

(defconst supreme-dotenv-mode--special-variable-regexp
  "[*@#?$!0_-]"
  "Regular expression matching special shell variables.")

(defconst supreme-dotenv-mode--substitution-regexp
  (concat "\\$"
	  "\\(?:"
	  "{[^}]+" "}"              ; ${VAR}
	  "\\|"
	  "([^)]+" ")"              ; $(cmd)
	  "\\|"
	  supreme-dotenv-mode--variable-name-regexp
	  "\\|"
	  supreme-dotenv-mode--special-variable-regexp
	  "\\)")
  "Regular expression matching variable and command substitutions.")

(defun supreme-dotenv-mode--in-double-quoted-string-p (pos)
  "Return non-nil if POS is inside a double-quoted string."
  (let ((state (syntax-ppss pos)))
    (and (nth 3 state)              ; Inside a string
	 (eq (char-after (nth 8 state)) ?\")))) ; The string delimiter is "

(defun supreme-dotenv-mode--syntax-error-matcher (limit)
  "Font-lock matcher for syntax errors in .env files.
Searches up to LIMIT for unquoted values."
  (when supreme-dotenv-highlight-syntax-errors
    (let (found)
      (while (and (not found)
		  (< (point) limit)
		  (re-search-forward
		   (concat "^[ \t]*"
			   "\\(?:export[ \t]+\\)?"
			   "\\(" supreme-dotenv-mode--variable-name-regexp "\\)"
			   "[ \t]*"
			   "[=:]"
			   "[ \t]*"
			   "\\([^\"'#\n \t]\\)")
		   limit t))
	(let* ((line-start-pos (match-beginning 0))
	       (line-end-pos (match-end 0))
	       (var-start (match-beginning 1))
	       (var-end (match-end 1))
	       (value-start (match-beginning 2))
	       (line-end (line-end-position))
	       (comment-pos (save-excursion
			      (goto-char value-start)
			      (if (re-search-forward "[ \t]#" line-end t)
				  (match-beginning 0)
				line-end)))
	       (value-end (or comment-pos line-end))
	       (value (buffer-substring-no-properties value-start value-end))
	       (value-trimmed (string-trim-right value))
	       (value-trimmed-len (length value-trimmed))
	       (ends-in-backslash (and (> value-trimmed-len 0)
				       (eq (aref value-trimmed (1- value-trimmed-len)) ?\\))))

	  (if (and (string-match-p "[ \t]" value-trimmed)
		   (not (string-match-p "[:/]" value-trimmed))
		   (not ends-in-backslash)) ; Don't flag if it's a line continuation
	      (progn
		(set-match-data (list line-start-pos line-end-pos
				      var-start var-end
				      value-start (+ value-start (length value-trimmed))))
		(setq found t))
	    ;; Not an error, move past this line
	    (goto-char (min (1+ (line-end-position)) (point-max))))))
      found)))

(defun supreme-dotenv-mode--substitution-matcher (limit)
  "Font-lock matcher for variable substitutions.
Searches up to LIMIT for $VAR, ${VAR}, $(cmd), etc."
  (let (found)
    (while (and (not found)
		(< (point) limit)
		(re-search-forward supreme-dotenv-mode--substitution-regexp limit t))
      (let ((match-start (match-beginning 0))
	    (match-end (match-end 0)))
	(if (and (supreme-dotenv-mode--in-double-quoted-string-p match-start)
		 (> match-start (point-min))
		 (eq (char-before match-start) ?\\))
	    ;; Escaped, skip it - move point forward by at least 1 char
	    (goto-char (1+ match-start))
	  ;; Valid match - but only if inside a double-quoted string
	  (when (supreme-dotenv-mode--in-double-quoted-string-p match-start)
	    (setq found t)))))
    found))

(defvar supreme-dotenv-mode-font-lock-keywords
  `(;; Export keyword
    (,(rx symbol-start "export" symbol-end (+ space))
     (0 'font-lock-keyword-face))

    ;; Syntax errors (must come before regular assignments)
    (supreme-dotenv-mode--syntax-error-matcher
     (2 'font-lock-warning-face t))

    ;; Variable assignments: KEY = VALUE or KEY : VALUE
    (,(concat "^[ \t]*"
	      "\\(?:export[ \t]+\\)?"
	      "\\(" supreme-dotenv-mode--variable-name-regexp "\\)"
	      "[ \t]*"
	      "[=:]")
     (1 'font-lock-variable-name-face))

    ;; This matches the VALUE part after = or :
    (,(rx (any ":" "=")
	  (* space)
	  (group (or (seq "'" (* (not (any "'"))) "'")      ; Single-quoted
		     (seq "\"" (* (not (any "\""))) "\"")))) ; Double-quoted
     (1 'font-lock-string-face))

    ;; This must come AFTER string highlighting to override it
    (supreme-dotenv-mode--substitution-matcher
     (0 'font-lock-variable-name-face prepend)))
  "Font-lock keywords for `supreme-dotenv-mode'.")

;;; Imenu

(defvar supreme-dotenv-mode-imenu-generic-expression
  `((nil
     ,(concat "^[ \t]*"
	      "\\(?:export[ \t]+\\)?"
	      "\\(" supreme-dotenv-mode--variable-name-regexp "\\)"
	      "[ \t]*"
	      "[=:]")
     1))
  "Imenu generic expression for `supreme-dotenv-mode'.
This allows quick navigation to variable definitions.")

;;; Mode Definition

;;;###autoload
(define-derived-mode supreme-dotenv-mode prog-mode "Dotenv"
  "Major mode for editing .env files in Emacs.

.env files are used to define environment variables in a KEY=VALUE
format.  This mode provides syntax highlighting, error detection,
and navigation features for these files.

\\{supreme-dotenv-mode-map}"
  :syntax-table supreme-dotenv-mode-syntax-table
  :group 'supreme-dotenv

  ;; Comment configuration
  (setq-local comment-start "# ")
  (setq-local comment-start-skip "#+[ \t]*")
  (setq-local comment-end "")
  (setq-local comment-column supreme-dotenv-comment-column)

  ;; Font lock
  (setq-local font-lock-defaults
	      '(supreme-dotenv-mode-font-lock-keywords
		nil  ; keywords-only
		nil  ; case-fold
		nil  ; syntax-alist
		nil  ; syntax-begin
		))

  ;; Imenu
  (setq-local imenu-generic-expression
	      supreme-dotenv-mode-imenu-generic-expression)
  (setq-local imenu-case-fold-search nil))

;;;###autoload
(add-to-list 'auto-mode-alist
	     '("\\.env\\(?:\\..*\\)?\\'" . supreme-dotenv-mode))

(provide 'supreme-dotenv)

;;; supreme-dotenv.el ends here
