Config = {}

Config.Model   = 'partytruck'          -- spawn name
Config.Command = 'party'               -- /party opens the menu
Config.Key     = 'F10'                 -- players can change it in FiveM key bindings

Config.Bpm          = 100              -- default light speed
Config.LightRange   = 90.0             -- metres from which the lights are drawn
Config.MusicRange   = 45               -- metres the music carries
Config.AutoStart    = true             -- show starts when someone first gets in
Config.Beams        = true             -- visible light beams
Config.BeamAlpha    = 26               -- beam strength, 0-255
Config.BallSpots    = 14               -- light rays from the mirror ball
Config.BallSpeed    = 1.2              -- how fast the mirror ball turns
Config.BallGlow     = 4.0              -- how brightly the mirror ball lights the truck
Config.TruckGlow    = 2.0              -- coloured glow around the truck, 0 = off
Config.SmokeKey     = 'U'              -- smoke, while sitting in the truck
Config.SmokeSeconds = 20               -- how long the smoke runs
Config.SmokeSize    = 0.9              -- coloured streams, 0.2 to 0.9
Config.CloudSize    = 0.8              -- ground clouds
Config.CrackerKey   = 'J'              -- crackers, while sitting in the truck
Config.Crackers     = 8                -- how many go up each time
Config.CrackerSize  = 1.5
Config.CrackerWait  = 12               -- seconds before the truck can fire again
Config.EffectVolume = 0.6              -- cracker and smoke sound, 0.0 to 1.0
Config.SpawnCommand = 'partytruck'     -- admin command that spawns the truck

Config.Snow         = true             -- falling snow around the truck
Config.SnowFlakes   = 45

-- Only these sites can be played, because every nearby player's game loads the link
Config.AllowedHosts = { 'youtube.com', 'youtu.be' }

-- Optional one-click songs:  { label = 'My song', url = 'https://www.youtube.com/watch?v=...' },
Config.Songs = {}

-- c = { GTA paint index for the LEDs, r, g, b for the light glow }
local RED, GREEN   = { 27, 255, 25, 15 },   { 92, 30, 255, 50 }
local WHITE, BLUE  = { 111, 235, 245, 255 },{ 70, 40, 130, 255 }
local GOLD, PINK   = { 89, 255, 190, 50 },  { 135, 255, 40, 170 }
Config.Modes = {
    christmas = { label = 'Christmas red & green', colors = { RED, GREEN } },
    snow      = { label = 'Snowy white & blue',    colors = { WHITE, BLUE } },
    gold      = { label = 'Gold & red',            colors = { GOLD, RED } },
    party     = { label = 'Full party',            colors = { RED, GOLD, GREEN, BLUE, PINK } },
}
