DQ = DQ or {}
-- Visual "sick weather" layer on top of the phase/night weather in client/DQ_NightClient.lua (fog, temperature, view distance).
-- Desaturation and overcast are applied through the ClimateManager "modded" layer on the client; the panel can switch them off.
DQ.World = { enabled = true, desaturation = 0.50, cloud = 0.85 }

-- Concussion (acoustic shock): while the ringing plays the player hears nothing else. Implemented by lowering the client's
-- sound/ambient/music option volumes (0..10) and fading them back. soundMul scales the world-sound volume (0 = silence).
DQ.Shock = DQ.Shock or { soundMul = 0.12, ambient = 0, music = 0, hold = 5, fade = 2.5 }

-- Switch for every mod sound that is triggered by game events (scenes played from the F10 panel always work).
DQ.Audio = DQ.Audio or { enabled = true }
return DQ.World
