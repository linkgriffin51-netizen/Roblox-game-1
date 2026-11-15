-- A shared module: both server and client scripts can require this.
local Hello = {}

function Hello.greet(name: string): string
	return "Hello, " .. name .. "!"
end

return Hello
