local config = require 'config.client'

local maxDistance = config.renderDistance
local isRendering = false
local isKeyHeld = false
local idsDisabled = false
local nametagsDisabled = false
local renderingDisabled = false

local function disableRendering()
    renderingDisabled = true
    isRendering = false
end

exports('disableRendering', disableRendering)

local function enableRendering()
    renderingDisabled = false
end

exports('enableRendering', enableRendering)

local function disableIds()
    idsDisabled = true
end

exports('disableIds', disableIds)

local function enableIds()
    idsDisabled = false
end

exports('enableIds', enableIds)

local function disableNametags()
    nametagsDisabled = true
end

exports('disableNametags', disableNametags)

local function enableNametags()
    nametagsDisabled = false
end

exports('enableNametags', enableNametags)

---@param value integer
local function setMaxDistance(value)
    maxDistance = value
end

exports('setMaxDistance', setMaxDistance)

local function resetMaxDistance()
    maxDistance = config.renderDistance
end

exports('resetMaxDistance', resetMaxDistance)

---@class Text3DParams
---@field coords vector3
---@field text string
---@field size? number
---@field color? { r: number; g: number; b: number; a: number }
---@field fontId? number

---@param data Text3DParams
local function draw3DText(data)
    local camCoords = GetFinalRenderedCamCoord()
    local distance = math.max(#(data.coords - camCoords), 0.5)

    local onScreen, screenX, screenY =
        GetScreenCoordFromWorldCoord(data.coords.x, data.coords.y, data.coords.z)
    if not onScreen then
        return
    end

    local size = data.size or 1
    local font = data.fontId or 0

    local fov = GetGameplayCamFov()
    local textScale = (0.55 * size * 2.0 / distance) * (100.0 / math.max(fov, 1.0))
    textScale = math.max(0.18, math.min(0.48, textScale))

    SetTextScale(0.0, textScale)
    SetTextFont(font)
    SetTextProportional(true)
    SetTextColour(
        data.color?.r or 255,
        data.color?.g or 255,
        data.color?.b or 255,
        data.color?.a or 255
    )
    SetTextOutline()

    BeginTextCommandDisplayText('STRING')
    SetTextCentre(true)
    AddTextComponentSubstringPlayerName(data.text)
    EndTextCommandDisplayText(screenX, screenY)
end

---@param ped number
---@return vector3
local function getPedHeadDisplayCoords(ped)
    if ped == 0 or not DoesEntityExist(ped) then
        return vec3(0.0, 0.0, 0.0)
    end

    local bone = GetPedBoneCoords(ped, 31086, 0.0, 0.0, 0.0)
    local body = GetEntityCoords(ped)
    local delta = #(bone - body)

    if delta < 0.05 or delta > 2.5 then
        return GetOffsetFromEntityInWorldCoords(ped, 0.0, 0.0, 1.0)
    end

    return bone + vec3(0.0, 0.0, 0.12)
end

local function startShowIdsLoop()
    if isRendering then
        return
    end

    isRendering = true

    CreateThread(function()
        while isRendering do
            if renderingDisabled then
                Wait(500)
                goto continue
            end

            local coords = GetEntityCoords(cache.ped)
            local camCoords = GetFinalRenderedCamCoord()
            local players = GetActivePlayers()
            local renderedAny = false
            local maxLabels = config.maxVisibleLabels or 28
            local losBypass = config.losBypassDistance or 4.0

            ---@class PlayerIdCandidate
            ---@field distCam number
            ---@field coords vector3
            ---@field text string

            ---@type PlayerIdCandidate[]
            local candidates = {}

            for i = 1, #players do
                local player = players[i]

                local playerPed = GetPlayerPed(player)
                if playerPed == 0 or not DoesEntityExist(playerPed) then
                    goto nextPlayer
                end

                local playerCoords = getPedHeadDisplayCoords(playerPed)
                local distToMe = #(coords - playerCoords)

                if player ~= cache.playerId and (distToMe < maxDistance) and IsEntityVisible(playerPed) then
                    local isTalking = NetworkIsPlayerTalking(player)
                    if not isKeyHeld and not isTalking then
                        goto nextPlayer
                    end

                    local canShow = isTalking
                        or distToMe <= losBypass
                        or HasEntityClearLosToEntity(cache.ped, playerPed, 17)

                    if canShow then
                        local serverId = GetPlayerServerId(player)
                        local state = Player(serverId).state
                        local username = state.username
                        local userId = serverId

                        local parts = {}

                        if userId and not idsDisabled then
                            parts[#parts + 1] = tostring(userId)
                        end

                        if username and not nametagsDisabled then
                            parts[#parts + 1] = username
                        end

                        if #parts > 0 then
                            local labelCoords = playerCoords + vec3(0.0, 0.0, 0.35)
                            local onScreen =
                                GetScreenCoordFromWorldCoord(labelCoords.x, labelCoords.y, labelCoords.z)
                            if not onScreen then
                                goto nextPlayer
                            end

                            local text = table.concat(parts, ' | ')
                            candidates[#candidates + 1] = {
                                distCam = #(labelCoords - camCoords),
                                coords = labelCoords,
                                text = text,
                                color = isTalking and { r = 44, g = 178, b = 199, a = 255 } or nil,
                            }
                        end
                    end
                end

                ::nextPlayer::
            end

            table.sort(candidates, function(a, b)
                return a.distCam < b.distCam
            end)

            local drawCount = math.min(#candidates, maxLabels)

            for i = 1, drawCount do
                local c = candidates[i]

                draw3DText({
                    coords = c.coords,
                    text = c.text,
                    color = c.color,
                    size = 1.25,
                })

                renderedAny = true
            end

            Wait(renderedAny and 0 or 250)
            ::continue::
        end

        isRendering = false
    end)
end

lib.addKeybind({
    name = 'showids',
    description = 'Hold to show Player IDs',
    defaultKey = 'LMENU',
    onPressed = function()
        isKeyHeld = true
    end,
    onReleased = function()
        isKeyHeld = false
    end,
})

startShowIdsLoop()
