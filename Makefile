.PHONY: test
test:
	nvim --headless -u test/init.lua -c "PlenaryBustedDirectory test/ {minimal_init = 'test/init.lua'}"

.PHONY: test_clean
test_clean:
	rm -rf .tests

.PHONY: lint
lint:
	stylua --check lua test
	selene lua test
