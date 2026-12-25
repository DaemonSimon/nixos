# modules/nixos/audio.nix
# Sound: PipeWire (pulse + alsa) with WirePlumber.
# Start defaults: after every login (WirePlumber start) the default output is
# the hearing aids and the default input is the USB PnP mic, without
# pavucontrol. Done by giving both the highest priority and by not
# restoring the last session's choices. Whatever is picked by hand
# afterwards stays until the next start.
#
# Hearing aids only, never the speakers by accident:
# - Silent fallback: a dummy output ("Stumm - Hörgeräte nicht verbunden")
#   ranks right below the hearing aids and above every speaker. When the
#   aids drop, sound goes into it (silence) instead of falling back to the
#   webcam/speakerphone or HDMI speakers. Real speakers still work when
#   picked by hand.
# - No headset profile (HFP/HSP) at all: the hearing aids are never used as
#   a microphone, and connecting no longer fails because the aids refuse
#   the headset profile ("Hands-Free ... Connection refused"). Applies to
#   every Bluetooth device; the PC has no Bluetooth headset that needs it.
# Device names come from `wpctl status` / `pw-dump`; they live in the let
# block below.
{ config, pkgs, ... }:
let
  # Default output: hearing aids (R-Unitron, 80:28:3C:E8:C5:96).
  hearingAidsSink = "bluez_output.80_28_3C_E8_C5_96.1";
  # Default input: USB PnP mic.
  micSource = "alsa_input.usb-0c76_USB_PnP_Audio_Device-00.mono-fallback";

  # Above every other device (WirePlumber gives them about 600-2200), so
  # these two win whenever nothing was picked by hand in this session.
  topPriority = 3000;
  # Silent fallback: below the aids, above all real outputs (max ~2200).
  fallbackPriority = 2500;
in
{
  security.rtkit.enable = true;
  services.pipewire = {
    enable = true;
    alsa.enable = true;
    alsa.support32Bit = true;
    pulse.enable = true;

    # Dummy output that only swallows sound (see header).
    extraConfig.pipewire."60-silent-fallback"."context.objects" = [
      {
        factory = "adapter";
        args = {
          "factory.name" = "support.null-audio-sink";
          "node.name" = "silent-fallback";
          "node.description" = "Stumm - Hörgeräte nicht verbunden";
          "media.class" = "Audio/Sink";
          "audio.position" = [ "FL" "FR" ];
          "priority.session" = fallbackPriority;
          "priority.driver" = fallbackPriority;
        };
      }
    ];

    # Becomes a wireplumber.conf.d/<name>.conf drop-in.
    # Only the music profiles (A2DP, LE audio), no headset profile (see header).
    wireplumber.extraConfig."50-no-bluetooth-headset"."monitor.bluez.properties" = {
      "bluez5.roles" = [ "a2dp_sink" "a2dp_source" "bap_sink" "bap_source" ];
    };

    wireplumber.extraConfig."50-start-defaults" = {
      "monitor.bluez.rules" = [
        {
          matches = [ { "node.name" = hearingAidsSink; } ];
          actions.update-props."priority.session" = topPriority;
        }
      ];
      "monitor.alsa.rules" = [
        {
          matches = [ { "node.name" = micSource; } ];
          actions.update-props."priority.session" = topPriority;
        }
      ];
      "wireplumber.settings" = {
        # Don't bring back the default devices picked in an earlier session,
        # so every start begins with the priorities above. Picking a default
        # by hand still works; it just isn't saved across restarts.
        "node.restore-default-targets" = false;
        # Don't send apps back to a device they were moved to in an earlier
        # session; new streams start on the default device.
        "node.stream.restore-target" = false;
      };
    };
  };
}
