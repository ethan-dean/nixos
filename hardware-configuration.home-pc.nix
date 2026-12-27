{
  zramSwap = {
    enable = true;
    memoryPercent = 50;
  };

  # Enable the modern amdgpu kernel driver for GCN 1.0 (Cape Verde / Southern Islands)
  boot.initrd.kernelModules = [ "amdgpu" ];
  boot.kernelParams = [
    "radeon.si_support=0"
    "amdgpu.si_support=1"
  ];

  hardware.graphics = {
    enable = true;
    enable32Bit = true;
  };
}
