{
  hardware.bluetooth.enable = true;

  # Turn off libinput's button debouncing for every mouse. ModelBouncingKeys
  # tells libinput the switches never bounce, so it passes clicks through
  # untouched. MatchUdevType=mouse also covers keyd's virtual pointer, which
  # re-emits the clicks of any mouse keyd has grabbed.
  environment.etc."libinput/local-overrides.quirks".text = ''
    [Disable Mouse Debounce]
    MatchUdevType=mouse
    ModelBouncingKeys=1
  '';
}
