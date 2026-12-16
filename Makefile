PLUGIN_ID := kde-desktop
PREFIX ?= /usr
USER_PLUGIN_DIR := $(or $(XDG_DATA_HOME),$(HOME)/.local/share)/waydeck/plugins/$(PLUGIN_ID)
SYS_PLUGIN_DIR := $(DESTDIR)$(PREFIX)/share/waydeck/plugins/$(PLUGIN_ID)

.PHONY: install-user uninstall-user install uninstall

install-user:
	install -Dm644 plugin.toml "$(USER_PLUGIN_DIR)/plugin.toml"
	install -Dm644 cover.svg "$(USER_PLUGIN_DIR)/cover.svg"
	install -Dm755 start-kde-desktop.sh "$(USER_PLUGIN_DIR)/start-kde-desktop.sh"
	@echo "Installed $(PLUGIN_ID) to $(USER_PLUGIN_DIR)"
	@echo "Click '重新扫描插件' in Waydeck Web UI (or restart waydeck-server) to activate."

uninstall-user:
	rm -rf "$(USER_PLUGIN_DIR)"
	@echo "Removed $(USER_PLUGIN_DIR)"

install:
	install -Dm644 plugin.toml "$(SYS_PLUGIN_DIR)/plugin.toml"
	install -Dm644 cover.svg "$(SYS_PLUGIN_DIR)/cover.svg"
	install -Dm755 start-kde-desktop.sh "$(SYS_PLUGIN_DIR)/start-kde-desktop.sh"

uninstall:
	rm -rf "$(SYS_PLUGIN_DIR)"
