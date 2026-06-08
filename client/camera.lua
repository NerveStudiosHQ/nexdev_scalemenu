--[[
    Cinematic scripted camera lifecycle + per-frame framing while the menu is open.
]]

function NexScale.startScaleCamera()
    local cam = NexScale.Config.camera
    if not (cam and cam.enabled) then return end
    if NexScale.scaleCam ~= nil then return end

    local ped = PlayerPedId()
    if not DoesEntityExist(ped) or IsPedInAnyVehicle(ped, false) then return end

    local coords = GetEntityCoords(ped)
    local heading = GetEntityHeading(ped)
    local rad = math.rad(heading)
    local distance = cam.distance or 3.0
    local camHeight = cam.height or 0.4
    local lookHeight = cam.lookAtHeight or 0.2
    local fov = cam.fov or 50.0

    local camX = coords.x - math.sin(rad) * distance
    local camY = coords.y + math.cos(rad) * distance
    local camZ = coords.z + camHeight

    -- Shift the look-at along the camera's right axis so the ped can sit
    -- off-center if Config.camera.lookAtSide is non-zero.
    local sideOffset = cam.lookAtSide or 0.0
    local lookX = coords.x - math.cos(rad) * sideOffset
    local lookY = coords.y - math.sin(rad) * sideOffset

    local startCoord = GetGameplayCamCoord()
    local startRot = GetGameplayCamRot(2)
    local startCam = CreateCamWithParams("DEFAULT_SCRIPTED_CAMERA",
        startCoord.x, startCoord.y, startCoord.z,
        startRot.x, startRot.y, startRot.z,
        fov, true, 2)

    NexScale.scaleCam = CreateCamWithParams("DEFAULT_SCRIPTED_CAMERA",
        camX, camY, camZ,
        0.0, 0.0, 0.0,
        fov, true, 2)
    PointCamAtCoord(NexScale.scaleCam, lookX, lookY, coords.z + lookHeight)

    NexScale.cameraInterpDone = false
    RenderScriptCams(true, false, 0, true, true)
    SetCamActiveWithInterp(NexScale.scaleCam, startCam, cam.inDuration or 800, 1, 1)

    CreateThread(function()
        Wait((cam.inDuration or 800) + 50)
        DestroyCam(startCam, false)
        NexScale.cameraInterpDone = true
    end)

    DisplayRadar(false)
end

function NexScale.stopScaleCamera()
    if NexScale.scaleCam == nil then return end

    local cam = NexScale.Config.camera or {}
    local endCoord = GetGameplayCamCoord()
    local endRot = GetGameplayCamRot(2)
    local endCam = CreateCamWithParams("DEFAULT_SCRIPTED_CAMERA",
        endCoord.x, endCoord.y, endCoord.z,
        endRot.x, endRot.y, endRot.z,
        cam.fov or 50.0, true, 2)

    SetCamActiveWithInterp(endCam, NexScale.scaleCam, cam.outDuration or 700, 1, 1)

    local closingCam = NexScale.scaleCam
    NexScale.scaleCam = nil
    NexScale.cameraInterpDone = false

    CreateThread(function()
        Wait((cam.outDuration or 700) + 50)
        RenderScriptCams(false, false, 0, true, true)
        DestroyCam(closingCam, false)
        DestroyCam(endCam, false)
    end)

    DisplayRadar(true)
end

-- Re-frame the scripted camera every frame so its VERTICAL position tracks
-- the ped's current height. Distance and side-offset stay constant — only
-- camZ and lookZ scale with heightScale.
function NexScale.updateScaleCameraFraming(heightScale)
    if NexScale.scaleCam == nil then return end
    local ped = PlayerPedId()
    if not DoesEntityExist(ped) then return end

    local coords = GetEntityCoords(ped)
    -- Use the heading the ped was facing when the menu opened — NOT the live
    -- pedHeading (which the rotation drag updates) — so the camera stays put
    -- while the ped spins in place.
    local heading = NexScale.cameraHeading or GetEntityHeading(ped)
    local rad = math.rad(heading)
    local h = heightScale or 1.0

    local cam = NexScale.Config.camera or {}
    local distance = cam.distance or 3.0
    local baseCamH = cam.height or 0.4
    local baseLookH = cam.lookAtHeight or 0.2
    local sideOffset = cam.lookAtSide or 0.0

    local camX = coords.x - math.sin(rad) * distance
    local camY = coords.y + math.cos(rad) * distance
    local camZ = coords.z + baseCamH * h

    local lookX = coords.x - math.cos(rad) * sideOffset
    local lookY = coords.y - math.sin(rad) * sideOffset
    local lookZ = coords.z + baseLookH * h

    SetCamCoord(NexScale.scaleCam, camX, camY, camZ)
    PointCamAtCoord(NexScale.scaleCam, lookX, lookY, lookZ)
end
