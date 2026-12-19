-- DeadQuota: every player spawns in a small group around the FOB site (north gas station, 8164,11268).
-- worldX/worldY = 300x300 cell (27,37), posX/posY = tile inside the cell. Only "unemployed" is listed: every profession falls back to it.
function SpawnPoints()
	return {
		unemployed = {
			{ worldX = 27, worldY = 37, posX = 64, posY = 168 },
			{ worldX = 27, worldY = 37, posX = 65, posY = 169 },
			{ worldX = 27, worldY = 37, posX = 63, posY = 170 },
			{ worldX = 27, worldY = 37, posX = 66, posY = 167 },
			{ worldX = 27, worldY = 37, posX = 62, posY = 166 },
			{ worldX = 27, worldY = 37, posX = 67, posY = 170 },
		}
	}
end
