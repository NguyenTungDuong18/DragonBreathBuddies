--!strict
-- Tự sinh bởi art/species/fit.py: chỗ đeo phụ kiện, tính từ gốc xương (stud).
local Fit: { [string]: { [string]: any } } = {}
Fit.Baby = {
	Fire = { neckBone = "Neck", neck = Vector3.new(0.000, 0.103, -0.058), neckAxis = Vector3.new(0.000, 0.853, -0.521), neckX = 0.390, neckZ = 0.448, horn = Vector3.new(-0.325, 1.075, -0.098), hornAxis = Vector3.new(-0.161, 0.972, 0.173), hornR = 0.104, head = Vector3.new(0.000, 1.500, -0.740), top = 3.13 },
	Ice = { neckBone = "Neck", neck = Vector3.new(0.000, 0.109, -0.049), neckAxis = Vector3.new(0.000, 0.853, -0.521), neckX = 0.407, neckZ = 0.419, horn = Vector3.new(-0.325, 1.075, -0.098), hornAxis = Vector3.new(-0.162, 0.972, 0.173), hornR = 0.104, head = Vector3.new(0.000, 1.500, -0.740), top = 3.07 },
	Storm = { neckBone = "Neck", neck = Vector3.new(0.000, 0.097, -0.068), neckAxis = Vector3.new(0.000, 0.853, -0.521), neckX = 0.393, neckZ = 0.443, horn = Vector3.new(-0.325, 1.075, -0.098), hornAxis = Vector3.new(-0.161, 0.972, 0.173), hornR = 0.104, head = Vector3.new(0.000, 1.500, -0.740), top = 3.20 },
	Wind = { neckBone = "Neck", neck = Vector3.new(0.000, 0.102, -0.059), neckAxis = Vector3.new(0.000, 0.853, -0.521), neckX = 0.366, neckZ = 0.448, horn = Vector3.new(-0.325, 1.075, -0.098), hornAxis = Vector3.new(-0.161, 0.972, 0.173), hornR = 0.104, head = Vector3.new(0.000, 1.500, -0.740), top = 3.10 },
}
Fit.Youth = {
	Fire = { neckBone = "Neck1", neck = Vector3.new(0.000, 0.437, 0.100), neckAxis = Vector3.new(0.000, 0.901, -0.434), neckX = 0.561, neckZ = 0.617, horn = Vector3.new(-0.389, 0.939, -0.131), hornAxis = Vector3.new(-0.250, 0.827, 0.504), hornR = 0.120, head = Vector3.new(0.000, 4.975, -3.080), top = 7.53 },
	Ice = { neckBone = "Neck1", neck = Vector3.new(0.000, 0.295, -0.194), neckAxis = Vector3.new(0.000, 0.901, -0.434), neckX = 0.641, neckZ = 0.603, horn = Vector3.new(-0.389, 0.939, -0.131), hornAxis = Vector3.new(-0.250, 0.827, 0.504), hornR = 0.120, head = Vector3.new(0.000, 4.975, -3.080), top = 6.79 },
	Storm = { neckBone = "Neck1", neck = Vector3.new(0.000, 0.440, 0.108), neckAxis = Vector3.new(0.000, 0.901, -0.434), neckX = 0.572, neckZ = 0.625, horn = Vector3.new(-0.389, 0.939, -0.131), hornAxis = Vector3.new(-0.250, 0.827, 0.504), hornR = 0.120, head = Vector3.new(0.000, 4.975, -3.080), top = 6.85 },
	Wind = { neckBone = "Neck1", neck = Vector3.new(0.000, 0.461, 0.151), neckAxis = Vector3.new(0.000, 0.901, -0.434), neckX = 0.676, neckZ = 0.673, horn = Vector3.new(-0.389, 0.939, -0.131), hornAxis = Vector3.new(-0.250, 0.827, 0.504), hornR = 0.120, head = Vector3.new(0.000, 4.975, -3.080), top = 6.99 },
}
Fit.Adult = {
	Fire = { neckBone = "Neck2", neck = Vector3.new(0.000, 0.538, 0.231), neckAxis = Vector3.new(0.000, 0.999, -0.038), neckX = 1.567, neckZ = 1.501, horn = Vector3.new(-0.606, 1.071, 0.093), hornAxis = Vector3.new(-0.238, 0.660, 0.712), hornR = 0.249, head = Vector3.new(0.000, 11.625, -5.611), top = 15.25 },
	Ice = { neckBone = "Neck2", neck = Vector3.new(0.000, 0.532, 0.084), neckAxis = Vector3.new(0.000, 0.999, -0.038), neckX = 1.403, neckZ = 1.314, horn = Vector3.new(-0.643, 1.079, 0.163), hornAxis = Vector3.new(-0.264, 0.584, 0.767), hornR = 0.276, head = Vector3.new(0.000, 11.625, -5.611), top = 15.86 },
	Storm = { neckBone = "Neck2", neck = Vector3.new(0.000, 0.532, 0.072), neckAxis = Vector3.new(0.000, 0.999, -0.038), neckX = 1.169, neckZ = 1.351, horn = Vector3.new(-0.579, 1.043, -0.037), hornAxis = Vector3.new(-0.305, 0.742, 0.597), hornR = 0.255, head = Vector3.new(0.000, 11.625, -5.611), top = 16.04 },
	Wind = { neckBone = "Neck2", neck = Vector3.new(0.000, 0.536, 0.183), neckAxis = Vector3.new(0.000, 0.999, -0.038), neckX = 1.282, neckZ = 1.334, horn = Vector3.new(-0.576, 0.977, 0.243), hornAxis = Vector3.new(-0.209, 0.314, 0.926), hornR = 0.223, head = Vector3.new(0.000, 11.625, -5.611), top = 15.00 },
}

return Fit
