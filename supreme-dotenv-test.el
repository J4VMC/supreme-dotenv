;;; supreme-dotenv-test.el --- Tests for supreme-dotenv-mode -*- lexical-binding: t; -*-

;; Copyright (C) 2025 Javier Miranda

;; Author: Javier Miranda
;; URL: https://github.com/J4VM/emacs-dotenv-plus-mode
;; Version: 1.0.0
;; Package-Requires: ((emacs "25.1"))
;; Keywords: languages, tests, convenience
;; SPDX-License-Identifier: GPL-3.0-or-later

;; This file is part of GNU Emacs.

;; This program is free software: you can redistribute it and/or modify
;; it under the terms of the GNU General Public License as published by
;; the Free Software Foundation, either version 3 of the License, or
;; (at your option) any later version.

;; This program is distributed in the hope that it will be useful,
;; but WITHOUT ANY WARRANTY; without even the implied warranty of
;; MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
;; GNU General Public License for more details.

;; You should have received a copy of the GNU General Public License
;; along with this program.  If not, see <https://www.gnu.org/licenses/>.

;;; Commentary:

;; This file contains ERT (Emacs Lisp Regression Testing) tests for
;; `supreme-dotenv-mode` (defined in `supreme-dotenv.el`).
;;
;; To run these tests:
;;
;; 1. `M-x load-file supreme-dotenv.el RET`
;; 2. `M-x load-file supreme-dotenv-test.el RET`
;; 3. `M-x ert RET`
;;

;;; Code:

(require 'ert)
(require 'supreme-dotenv)

;;; Test Helpers

(defun supreme-dotenv-test-get-face-at (pos)
  "Get the 'face text property at POS."
  (get-text-property pos 'face))

(defun supreme-dotenv-test--face-inherits-p (face ancestor)
  "Return non-nil if FACE inherits from ANCESTOR.
Compatible with Emacs 25."
  (let ((faces (if (listp face) face (list face))))
    (catch 'found
      (while faces
	(let* ((f (pop faces))
	       (f (if (facep f) f nil))) ; Ensure it's a valid face symbol or nil
	  (when (eq f ancestor)
	    (throw 'found t))
	  (when f
	    (let ((inherit (face-attribute f :inherit nil t)))
	      (if (listp inherit)
		  (setq faces (append inherit faces))
		(when inherit
		  (push inherit faces)))))))
      nil)))

(defmacro supreme-dotenv-test-with-font-lock (content &rest body)
  "Run a test with CONTENT in a `supreme-dotenv-mode' buffer with font-lock.
The buffer is fontified before BODY is executed."
  `(with-temp-buffer
     (supreme-dotenv-mode)
     (insert ,content)
     (goto-char (point-min))
     ;; Ensure the buffer is fontified
     (font-lock-ensure (point-min) (point-max))
     ,@body))

;;; Tests

(ert-deftest supreme-dotenv-test-basic-assignment ()
  "Test highlighting for basic KEY=VALUE assignments."
  (supreme-dotenv-test-with-font-lock "FOO=BAR"
				      ;; Check "FOO"
				      (should (eq (supreme-dotenv-test-get-face-at 2) 'font-lock-variable-name-face))
				      ;; Check "BAR" (should be default/nil face)
				      (should (eq (supreme-dotenv-test-get-face-at 5) nil)))

  (supreme-dotenv-test-with-font-lock "FOO:BAR"
				      ;; Check "FOO"
				      (should (eq (supreme-dotenv-test-get-face-at 2) 'font-lock-variable-name-face))
				      ;; Check "BAR"
				      (should (eq (supreme-dotenv-test-get-face-at 5) nil))))

(ert-deftest supreme-dotenv-test-export-keyword ()
  "Test highlighting for 'export' keyword."
  (supreme-dotenv-test-with-font-lock "export VAR=1"
				      ;; Check "export"
				      (should (eq (supreme-dotenv-test-get-face-at 2) 'font-lock-keyword-face))
				      ;; Check "VAR"
				      (should (eq (supreme-dotenv-test-get-face-at 8) 'font-lock-variable-name-face))))

(ert-deftest supreme-dotenv-test-comment ()
  "Test highlighting for comments."
  (supreme-dotenv-test-with-font-lock "KEY=VAL # A comment"
				      ;; Check "KEY"
				      (should (eq (supreme-dotenv-test-get-face-at 2) 'font-lock-variable-name-face))
				      ;; Check "#" (at pos 9)
				      (should (supreme-dotenv-test--face-inherits-p (supreme-dotenv-test-get-face-at 9) 'font-lock-comment-face))
				      ;; Check "t" (at pos 15)
				      (should (supreme-dotenv-test--face-inherits-p (supreme-dotenv-test-get-face-at 15) 'font-lock-comment-face))))

(ert-deftest supreme-dotenv-test-dotted-variable ()
  "Test highlighting for variable names containing dots."
  (supreme-dotenv-test-with-font-lock "LOGGING.LEVEL=DEBUG"
				      ;; Check "LOGGING.LEVEL"
				      (should (eq (supreme-dotenv-test-get-face-at 8) 'font-lock-variable-name-face))))

(ert-deftest supreme-dotenv-test-string-highlighting ()
  "Test highlighting for quoted strings."
  (supreme-dotenv-test-with-font-lock "SINGLE='foo'\nDOUBLE=\"bar\""
				      (should (supreme-dotenv-test--face-inherits-p (supreme-dotenv-test-get-face-at 9) 'font-lock-string-face))
				      (should (supreme-dotenv-test--face-inherits-p (supreme-dotenv-test-get-face-at 23) 'font-lock-string-face))))

(ert-deftest supreme-dotenv-test-substitutions ()
  "Test highlighting for variable substitutions."
  (supreme-dotenv-test-with-font-lock "VAL=\"$VAR ${OTHER} $(cmd) $?\""
				      (should (supreme-dotenv-test--face-inherits-p (supreme-dotenv-test-get-face-at 6) 'font-lock-variable-name-face))
				      (should (supreme-dotenv-test--face-inherits-p (supreme-dotenv-test-get-face-at 11) 'font-lock-variable-name-face))
				      (should (supreme-dotenv-test--face-inherits-p (supreme-dotenv-test-get-face-at 20) 'font-lock-variable-name-face))
				      (should (supreme-dotenv-test--face-inherits-p (supreme-dotenv-test-get-face-at 27) 'font-lock-variable-name-face))
				      (should (supreme-dotenv-test--face-inherits-p (supreme-dotenv-test-get-face-at 5) 'font-lock-string-face))))

(ert-deftest supreme-dotenv-test-escaped-substitution ()
  "Test that escaped substitutions are highlighted as strings."
  (supreme-dotenv-test-with-font-lock "ESCAPED=\"\\$VAR\""
				      ;; Check "\$VAR"
				      (should (eq (supreme-dotenv-test-get-face-at 11) 'font-lock-string-face))
				      (should (not (eq (supreme-dotenv-test-get-face-at 11) 'font-lock-variable-name-face)))
				      (should (eq (supreme-dotenv-test-get-face-at 12) 'font-lock-string-face))
				      (should (eq (supreme-dotenv-test-get-face-at 13) 'font-lock-string-face))))

(ert-deftest supreme-dotenv-test-error-highlighting-enabled ()
  "Test syntax error highlighting when enabled."
  (let ((supreme-dotenv-highlight-syntax-errors t))
    ;; 1. Test error case: unquoted value with space
    (supreme-dotenv-test-with-font-lock "BAD=foo bar"
					;; Check "foo bar" - should be a warning
					(should (eq (supreme-dotenv-test-get-face-at 5) 'font-lock-warning-face))
					(should (eq (supreme-dotenv-test-get-face-at 8) 'font-lock-warning-face)))

    ;; 2. Test OK case: quoted value with space
    (supreme-dotenv-test-with-font-lock "GOOD=\"foo bar\""
					(should (eq (supreme-dotenv-test-get-face-at 7) 'font-lock-string-face))
					(should (not (eq (supreme-dotenv-test-get-face-at 7) 'font-lock-warning-face))))

    ;; 3. Test OK case: path-like value with /
    (supreme-dotenv-test-with-font-lock "PATH_A=foo/bar"
					(should (not (eq (supreme-dotenv-test-get-face-at 8) 'font-lock-warning-face))))

    ;; 4. Test OK case: path-like value with :
    (supreme-dotenv-test-with-font-lock "PATH_B=C:\\foo"
					(should (not (eq (supreme-dotenv-test-get-face-at 8) 'font-lock-warning-face))))

    ;; 5. Test OK case: value with space before comment
    (supreme-dotenv-test-with-font-lock "OK=value # comment"
					(should (not (eq (supreme-dotenv-test-get-face-at 4) 'font-lock-warning-face)))
					;; Check "#" (at pos 10)
					(should (supreme-dotenv-test--face-inherits-p (supreme-dotenv-test-get-face-at 10) 'font-lock-comment-face)))))

(ert-deftest supreme-dotenv-test-error-highlighting-disabled ()
  "Test syntax error highlighting when disabled."
  (let ((supreme-dotenv-highlight-syntax-errors nil))
    (supreme-dotenv-test-with-font-lock "BAD=foo bar"
					;; Should just be default face, no warning
					(should (eq (supreme-dotenv-test-get-face-at 6) nil))
					(should (not (eq (supreme-dotenv-test-get-face-at 6) 'font-lock-warning-face))))))

;;; NEW TEST ADDED HERE
(ert-deftest supreme-dotenv-test-multiline-support ()
  "Test multi-line value support using backslash continuation."
  ;; Test 1: Quoted multi-line
  (supreme-dotenv-test-with-font-lock "MY_QUOTED=\"line one\\\nline two\"\n"
				      ;; Check "line two" (at pos 19)
				      (should (supreme-dotenv-test--face-inherits-p (supreme-dotenv-test-get-face-at 19) 'font-lock-string-face)))

  ;; Test 2: Unquoted multi-line (should NOT be an error)
  (supreme-dotenv-test-with-font-lock "MY_UNQUOTED=value one\\\nvalue two\n"
				      ;; Check "value one" (at pos 19, which is 'e' in 'one')
				      (should-not (supreme-dotenv-test--face-inherits-p (supreme-dotenv-test-get-face-at 19) 'font-lock-warning-face))))
;;; END OF NEW TEST

(ert-deftest supreme-dotenv-test-imenu ()
  "Test imenu support for variable definitions."
  (with-temp-buffer
    (supreme-dotenv-mode)
    (insert "VAR_A=1\n"
	    "export VAR_B=2\n"
	    "\n"
	    "# COMMENT\n"
	    "VAR.C=3\n")
    (goto-char (point-min))
    ;; Set local imenu variable from the mode's default
    (setq-local imenu-generic-expression supreme-dotenv-mode-imenu-generic-expression)

    ;; Get the alist, remove "Rescan", and extract just the names.
    (let* ((index-alist (imenu--make-index-alist))
	   ;; Remove the "*Rescan*" entry, which is auto-added
	   (filtered-alist (if (string= (caar index-alist) "*Rescan*")
			       (cdr index-alist)
			     index-alist))
	   ;; Extract just the names
	   (index-names (mapcar #'car filtered-alist)))

      ;; Now, just test the names.
      (should (equal
	       '("VAR_A" "VAR_B" "VAR.C")
	       index-names)))))

(ert-deftest supreme-dotenv-test-syntax-table ()
  "Test character syntax properties."
  (with-temp-buffer
    (supreme-dotenv-mode)
    ;; Use (aref (syntax-table) CHAR) and `equal` for all checks
    (should (equal (aref (syntax-table) ?#) (string-to-syntax "<")))  ; Comment start
    ;; MODIFIED LINE: Check for 'b' flag
    (should (equal (aref (syntax-table) ?\n) (string-to-syntax ">b"))) ; Comment end, 'b' flag
    (should (equal (aref (syntax-table) ?') (string-to-syntax "\"")))  ; String
    (should (equal (aref (syntax-table) ?\") (string-to-syntax "\""))) ; String
    (should (equal (aref (syntax-table) ?.) (string-to-syntax "_")))  ; Word constituent
    (should (equal (aref (syntax-table) ?$) (string-to-syntax "'")))  ; Expression prefix
    ))

(ert-deftest supreme-dotenv-test-auto-mode ()
  "Test if the mode is auto-selected for .env files."
  ;; Test the exact function associated with the file patterns
  (should (eq (cdr (assoc "\\.env\\(?:\\..*\\)?\\'" auto-mode-alist))
	      'supreme-dotenv-mode)))

(provide 'supreme-dotenv-test)

;;; supreme-dotenv-test.el ends here
