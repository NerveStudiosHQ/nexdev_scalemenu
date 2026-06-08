--[[
    Input control while the menu is open:
      • Movement disabled so the ped stays put without FreezeEntityPosition
        (which causes T-pose when combined with per-frame matrix writes).
      • Weapon controls disabled when Config.blockWeapons is true.

    Also handles the resource-stop safety cleanup.
]]

CreateThread(function()
    while true do
        if NexScale.menuOpen then
            DisableControlAction(0, 21, true)  -- sprint
            DisableControlAction(0, 22, true)  -- jump
            DisableControlAction(0, 23, true)  -- enter vehicle
            DisableControlAction(0, 30, true)  -- move LR
            DisableControlAction(0, 31, true)  -- move UD
            DisableControlAction(0, 32, true)  -- move up
            DisableControlAction(0, 33, true)  -- move down
            DisableControlAction(0, 34, true)  -- move left
            DisableControlAction(0, 35, true)  -- move right

            if NexScale.Config.blockWeapons then
                DisablePlayerFiring(PlayerId(), true)
                DisableControlAction(0, 24,  true) -- attack
                DisableControlAction(0, 25,  true) -- aim
                DisableControlAction(0, 257, true) -- attack2
                DisableControlAction(0, 263, true) -- melee attack 1
                DisableControlAction(0, 264, true) -- melee attack 2
                DisableControlAction(0, 140, true) -- melee light
                DisableControlAction(0, 141, true) -- melee heavy
                DisableControlAction(0, 142, true) -- melee alternate
                DisableControlAction(0, 37,  true) -- weapon wheel
            end
            Wait(0)
        else
            Wait(250)
        end
    end
end)

AddEventHandler('onResourceStop', function(resourceName)
    if GetCurrentResourceName() ~= resourceName then return end
    if NexScale.scaleCam ~= nil then
        RenderScriptCams(false, false, 0, true, true)
        DestroyCam(NexScale.scaleCam, false)
        NexScale.scaleCam = nil
    end
    NexScale.cameraInterpDone = false
    DisplayRadar(true)
    NexScale.menuOpen = false
end)
