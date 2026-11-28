function HUDManager:reset_floating_healthbar()
	self._healthbar_panel = self._healthbar_panel or self:panel(PlayerBase.PLAYER_INFO_HUD_FULLSCREEN_PD2)

	self._next_unit_raycast_t = 0

	self._unit_slotmask, self._unit_slot_mask_empty = FloatingHealthbars:character_slot_mask()
	self._shield_slotmask = managers.slot:get_mask("enemy_shield_check")
	self._wall_slotmask = managers.slot:get_mask("bullet_blank_impact_targets") - self._shield_slotmask

	if self._unit_healthbar and self._unit_healthbar:alive() then
		self._unit_healthbar:destroy()
		self._unit_healthbar = nil
		self:update_floating_healthbar(0)
	end
end

function HUDManager:_raycast_floating_healthbar(from, to)
	local unit_rays
	if FloatingHealthbars.settings.extended_raycast then
		unit_rays = World:raycast_all("ray", from, to, "slot_mask", self._unit_slotmask, "sphere_cast_radius", 30)
	else
		local ray = World:raycast("ray", from, to, "slot_mask", self._unit_slotmask, "sphere_cast_radius", 30)
		unit_rays = ray and { ray } or {}
	end
	local wall_ray = #unit_rays > 0 and World:raycast("ray", from, to, "slot_mask", self._wall_slotmask)
	local max_dis = wall_ray and wall_ray.distance - 50 or math.huge
	return unit_rays, max_dis
end

local pos_to = Vector3()
function HUDManager:update_floating_healthbar(t)
	if self._next_unit_raycast_t > t then
		return
	end

	self._next_unit_raycast_t = t + 0.05

	local player = managers.player:local_player()
	local settings = FloatingHealthbars.settings
	if not alive(player) or self._unit_slot_mask_empty or settings.loud_only and managers.groupai and managers.groupai:state():whisper_mode() then
		if self._unit_healthbar and self._unit_healthbar:alive() then
			self._unit_healthbar:destroy()
			self._unit_healthbar = nil
		end
		return
	end

	local cam = player:camera()
	local pos_from = cam:position()
	mvector3.set(pos_to, cam:forward())
	mvector3.multiply(pos_to, player:movement():current_state():in_steelsight() and settings.max_distance_ads or settings.max_distance)
	mvector3.add(pos_to, pos_from)

	local valid_unit
	local checked_units = {}
	local unit_rays, max_dis = self:_raycast_floating_healthbar(pos_from, pos_to)
	for _, ray in ipairs(unit_rays) do
		if ray.distance > max_dis then
			break
		end

		local unit = ray.unit
		if not checked_units[unit:key()] then
			checked_units[unit:key()] = unit

			if unit:in_slot(self._shield_slotmask) and unit:parent() and unit:parent():in_slot(self._unit_slotmask) then
				unit = unit:parent()
			end

			if EnemyHealthBar.is_valid_unit(unit) then
				valid_unit = unit
				break
			end
		end
	end

	if self._unit_healthbar and (self._unit_healthbar._unit ~= valid_unit or not self._unit_healthbar:alive()) then
		self._unit_healthbar:hide()
		self._unit_healthbar = nil
	end

	if not self._unit_healthbar and valid_unit then
		self._unit_healthbar = valid_unit:unit_data()._healthbar or EnemyHealthBar:new(self._healthbar_panel, valid_unit)
		self._unit_healthbar:show(t == 0)
	end
end

Hooks:PostHook(HUDManager, "init_finalize", "init_finalize_enemy_health_bars", HUDManager.reset_floating_healthbar)
Hooks:PostHook(HUDManager, "update", "update_enemy_health_bars", HUDManager.update_floating_healthbar)
