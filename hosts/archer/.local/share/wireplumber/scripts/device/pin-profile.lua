-- Pin a fixed profile on selected devices, ignoring port availability.
--
-- WirePlumber's stock selectors (find-stored / find-preferred / find-best) all
-- skip profiles whose port is "available = no" and re-run on every availability
-- change. For an AV receiver on HDMI that means: receiver in standby -> its pin
-- reads unavailable -> the card flips to another pin or "off" -> the AVR sink
-- vanishes. This hook runs first and selects the pinned profile unconditionally,
-- so the sink always exists (idle while the receiver sleeps).
--
-- Registered from ~/.config/wireplumber/wireplumber.conf.d/50-gpu-hdmi-avr.conf.

cutils = require ("common-utils")
log = Log.open_topic ("s-device")

local PINS = {
  -- RX 9070 HDMI audio: pin 2 = DRM HDMI-A-1 = Marantz AVR, 5.1
  ["alsa_card.pci-0000_03_00.1"] = "output:hdmi-surround-extra2",
}

SimpleEventHook {
  name = "device/pin-profile",
  before = { "device/find-stored-profile", "device/find-preferred-profile", "device/find-best-profile" },
  interests = {
    EventInterest {
      Constraint { "event.type", "=", "select-profile" },
    },
  },
  execute = function (event)
    local device = event:get_subject ()
    local dev_name = device.properties["device.name"] or ""
    local want = PINS[dev_name]
    if not want then
      return
    end
    for p in device:iterate_params ("EnumProfile") do
      local profile = cutils.parseParam (p, "EnumProfile")
      if profile and profile.name == want then
        log:info (device, string.format ("Pinned profile '%s' for device '%s'", want, dev_name))
        event:set_data ("selected-profile", profile)
        return
      end
    end
    log:warning (device, string.format ("Pinned profile '%s' not found on '%s'", want, dev_name))
  end
}:register()
