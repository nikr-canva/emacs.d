;;; init-local.el --- Local additions  -*- lexical-binding: t; -*-

;;; Commentary:
;;

;;; Code:

(setq trusted-content
      (append trusted-content
              '("~/.emacs.d/lisp/")
              '("~/work/")))


;;; <OPTION> as SUPER (S-*).
(when *is-a-mac*
  (setq mac-option-modifier 'super))

(setq-default fill-column 100)

;;; Theme
(when (maybe-require-package 'color-theme-sanityinc-tomorrow)
  (load-theme 'sanityinc-tomorrow-night)) 

;;; We need some extra env vars so git works properly.
(require-package 'exec-path-from-shell)

(with-eval-after-load 'exec-path-from-shell
  (dolist (var '("CODER_AGENT_URL" "CODER_AGENT_AUTH" "CODER_AGENT_TOKEN" "GIT_ASKPASS" "GIT_SSH_COMMAND"))
    (add-to-list 'exec-path-from-shell-variables var)))
(exec-path-from-shell-initialize)

;; Async packcge compiles etc.

;;(when (maybe-require-package 'async)
;;  (dired-async-mode 1)
;;  (async-bytecomp-package-mode 1)
;;  )

;;; Treemacs
(when (maybe-require-package 'treemacs)
  (require-package 'treemacs-projectile)
  (setq-default treemacs-display-current-project-exclusively t)
  (setq-default treemacs-project-follow-mode)
  (treemacs-resize-icons 10)
  (setq-default treemacs-text-scale 1)
  (setq-default treemacs-indentation 1))

(with-eval-after-load 'ag
  (add-to-list 'ag-ignore-list "projectile.cache"))

(require-package 'projectile-speedbar)

;;; Bazel

(maybe-require-package 'bazel)

;;; Make it not complain when opening big TAGS files
(setq large-file-warning-threshold 1200000000)

(setq desktop-restore-eager 5)

;; Terminal sessions share the desktop file with the GUI; restoring a
;; frameset saved from a tty frame hangs the GUI.  So terminal sessions
;; neither save nor restore frames, only buffers.
(unless initial-window-system
  (setq desktop-restore-frames nil))

;;; jsonnet-mode
(when (require-package 'jsonnet-mode)
  (add-hook 'jsonnet-mode-hook 'eglot-ensure))

(with-eval-after-load 'eglot
  (add-to-list
   'eglot-server-programs '(jsonnet-mode . ("jsonnet-lsp" "lsp"))))

(when (require-package 'kubernetes)
  (fset 'k8s 'kubernetes-overview))


;;; org-mode
(setq org-agenda-files (list "~/work/notes.org" "~/work/org/" "~/work/nikr/org/"))
(add-hook 'org-mode-hook 'visual-line-mode)

(defun nikr/add-note (type text &optional tag)
  "Captures an org mode note using the template key TYPE with content TEXT, labelled with TAGs."
  (interactive "sType:\nsBody:\nsTag")
  (org-capture-string (concat text " " (unless (string-empty-p tag) (concat ":" tag ": "))) type)
  )

(require 'org-protocol)
(setq org-capture-templates
      `(("t" "todo" entry (file+olp "~/work/org/notes.org" "Todos")
         "* TODO %?\n%T\n" :clock-resume t)
        ("n" "note" entry (file+olp "~/work/org/notes.org" "Notes")
         "* %? \n%T\n%a\n" :clock-resume t :prepend t)
        ("g" "G&I note" entry (file+olp+datetree "~/work/org/gandi.org")
         "* %? :%^{WHO}:" :jump-to-captured t :tree-type month)
        ("l" "Link" entry (file+olp+datetree "~/work/notes.org" "Links" ) "Link: %a\n) ")
        ("m" "meeting notes" entry (file+olp+datetree "~/work/org/meetings.org")
         "* With %^{ATTENDEES} about %^{TOPIC} [/] :%^{TYPE|1on1|sync|ops|leadership}:
:PROPERTIES:
:ATTENDEES: %\\1
:TOPIC: %\\2
:TYPE: %\\3
:END:
** Notes
%?
** Actions
- [ ]"  :jump-to-captured t)
        ("a" "automated templates")
        ("an" "note" entry (file+olp "~/work/org/notes.org" "Notes")
         "* %i\n%T\n%a\n" :immediate-finish t :prepend t)
        ("ag" "G&I note" entry (file+olp+datetree "~/work/org/gandi.org")
         "* %i" :tree-type month :immediate-finish t)
        ("at" "todo" entry (file+olp "~/work/org/notes.org" "Todos")
         "* TODO %i\n%T\n" :clock-resume t :immediate-finish t)
        ))

(with-eval-after-load 'org
  (when (maybe-require-package 'org-journal)
    (setq org-journal-dir "~/work/org/journal")
    (setq org-journal-file-type 'weekly)
    )
  )


(when (require-package 'go-mode)
  (require-package 'eglot)
  (with-eval-after-load 'eglot
    (add-to-list
     'eglot-server-programs '(go-mode . ("gopls" "serve"))))
  (add-hook 'go-mode-hook 'eglot-ensure)
  (with-eval-after-load 'flymake-flycheck
    (add-to-list 'flycheck-disabled-checkers 'go-gofmt))
  )

;;; TRAMP for devboxes
(eval-after-load 'tramp '(setenv "SHELL" "/bin/bash"))
(setq tramp-terminal-type "tramp")
(customize-set-variable 'tramp-default-method "rpc")
(setq tramp-copy-size-limit (* 1024 1024) ;; 1MB
      tramp-verbose 2)

(use-package tramp-rpc
  :after tramp
  :vc (:url "https://github.com/ArthurHeymans/emacs-tramp-rpc"
            :rev :newest
            :lisp-dir "lisp"))


(defun nikr--1password-construct-query-path
    (_backend _type host user _port)
  "Construct the full entry-path for the 1password entry for HOST and USER.
Usually starting with the `auth-source-1password-vault', followed
by host and user, but with '^' replaced in the user name by '_'.
This is particularly so that Emacs forge will work."
  ;; Return nil when HOST or USER is missing (e.g. TRAMP host completion
  ;; queries auth-source with no user); `auth-source-1password-search'
  ;; treats a nil reference as "skip this backend".
  (when (and (stringp host) (stringp user))
    (mapconcat #'identity
               (list
                auth-source-1password-vault
                host
                (string-replace "^" "_" user))
               "/")))

;;; 1password integration
(when (maybe-require-package 'auth-source-1password)
  (setq auth-source-1password-vault "Employee")
  (setq auth-source-1password-construct-secret-reference
        'nikr--1password-construct-query-path)
  (auth-source-1password-enable))


;; make orderless completion style more fuzzy by default
(when (maybe-require-package 'orderless)
  (setq-default orderless-matching-styles
                '(orderless-literal orderless-regexp orderless-flex)))

;; autoformat for lisp files. mainly this one.
(when (maybe-require-package 'elisp-autofmt)
  (add-hook 'emacs-lisp-mode-hook 'elisp-autofmt-mode))

(require-package 'systemd)


(when (maybe-require-package 'smart-mode-line)
  ;; (if (maybe-require-package 'smart-mode-line-powerline-theme
  ;;    (setq sml/theme 'smart-mode-line-powerline)
  (setq sml/theme 'dark)
  ;;)
  (sml/setup))


(when (use-package mcp-server
        :vc (:url "https://github.com/rhblind/emacs-mcp-server" :rev :newest)
        :config (add-hook 'emacs-startup-hook #'mcp-server-start-unix)
        )
  (setq mcp-server-emacs-tools-enabled 'all)
  (setq mcp-server-security-prompt-for-permissions t)
  (setq mcp-server-security-sensitive-file-patterns
        '("~/.authinfo*" "~/.netrc*" "~/.ssh/" "~/.gnupg/"))
  )

(defun mb/forge-browse-after-create-pr (value headers status req)
  (if-let ((url (assoc 'html_url value)))
      (browse-url (cdr url))))


;; magit forge, not the other one.
(when (maybe-require-package 'forge)
  (add-hook 'forge-post-submit-callback 'mb/forge-browse-after-create-pr)
  (add-hook 'forge-post-mode-hook (lambda () (set-fill-column 72)))
  (setq-default forge-pull-notifications "Pull notifications"))

(when (maybe-require-package 'org-alert)
  (when (eq system-type 'darwin)
    (setq-default alert-default-style 'osx-notifier)))

;; terraform
(when (require-package 'terraform-mode)
  (when (maybe-require-package 'company-terraform)
    (company-terraform-init)
    (add-hook 'terraform-mode-hook
              (company-mode t)))
  (when (maybe-require-package 'eglot)
    (add-hook 'terraform-mode-hook 'eglot-ensure)))

(when (require-package 'git-link)
  (global-set-key (kbd "C-c n l") #'git-link-dispatch--copy)
  (global-set-key (kbd "C-c n o") #'git-link-dispatch--open)
  )

;; My google sync things
(add-to-list 'load-path "/Users/nikr/src/org-gws")
(require 'org-gws)

(setq org-gws-calendars '("nikr@canva.com"))   ; add the calendar names you want
(setq org-gws-output-file "~/work/org/gcal.org")
(setq org-gws-command '("otter" "gws"))
(setq org-gws-past-days 5)
(setq org-gws-future-days 30)
(setq org-gws-include-description 1)
(org-gws-auto-sync-mode 1)                       ; optional: keep it fresh automatically


(when (maybe-require-package 'agent-shell)
  (setq agent-shell-preferred-agent-config 'claude-code)
  (setq agent-shell-activity-group-header-label-function
        #'agent-shell-activity-group-count-label)
  (setopt agent-shell-busy-submit-default-function
          #'agent-shell-busy-submit-steer)
  (setopt agent-shell-busy-submit-override-function
          #'agent-shell-busy-submit-queue)
  (setopt agent-shell-show-cost-indicator t)
  (use-package agent-shell-tramp
    :vc (:url "https://github.com/junyi-hou/agent-shell-tramp" :rev :newest)
    :after agent-shell
    :config
    (agent-shell-tramp-mode 1))
  )


;;; disable all the VC backends otehr than git.
(setq vc-handled-backends '(Git))

;;; Forge frontend thing.
(when (file-directory-p "~/src/bellows")
  (add-to-list 'load-path "~/src/bellows")
  (require 'bellows)
  (global-set-key (kbd "C-c f") #'bellows))

(provide 'init-local)

;;; init-local.el ends here
