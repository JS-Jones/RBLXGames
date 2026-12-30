--!strict
-- Main (client): thin bootstrap for the M0 fork feel test. Everything lives in App and the modules beside it.
local App = require(script.Parent:WaitForChild("App"))
App.CourseName = "preview"
App.Start()
