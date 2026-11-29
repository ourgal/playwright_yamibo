install-browser:
	@pnpm install
	@pnpm exec patchright install chromium

all:
	@pnpm exec patchright test --headed tests/signin.spec.ts

auth:
	@pnpm exec patchright test --headed tests/auth.setup.ts

tsdm-auth:
	@pnpm exec patchright test --headed tests/tsdm-auth.setup.ts

tsdm-signin:
	@pnpm exec patchright test --headed tests/tsdm-signin.spec.ts

tsdm-redpacket:
	@pnpm exec patchright test --headed tests/tsdm-redpacket.spec.ts

tuiliz-auth:
	@pnpm exec patchright test --headed tests/tuiliz-auth.setup.ts

tuiliz-signin:
	@pnpm exec patchright test --headed tests/tuiliz-signin.spec.ts

auth-all:
	@$(MAKE) auth
	@$(MAKE) tsdm-auth
	@$(MAKE) tuiliz-auth

signin-all:
	@$(MAKE) all
	@$(MAKE) tsdm-signin
	@$(MAKE) tsdm-redpacket
	@$(MAKE) tuiliz-signin

# Daily unattended run via Windows Task Scheduler. Interactive logon mode on
# purpose: the specs are --headed and need a desktop session. Hidden so it does
# not clutter the task list; output goes to signin.log next to run-signin.bat.
TASK := yamibo-daily-signin
TASK_TIME := 09:00

schedule:
	@schtasks /create /tn $(TASK) /tr "$(CURDIR)/run-signin.bat" /sc daily /st $(TASK_TIME) /f
	@powershell -NoProfile -Command '$$t = Get-ScheduledTask -TaskName $(TASK); $$t.Settings.Hidden = $$true; Set-ScheduledTask -TaskName $(TASK) -Settings $$t.Settings' >/dev/null
	@echo "scheduled $(TASK) daily at $(TASK_TIME) (hidden)"

unschedule:
	@schtasks /delete /tn $(TASK) /f
