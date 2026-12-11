{ dockerTools }:
{
  octo = dockerTools.pullImage {
    imageName = "ghcr.io/winters27/octo";
    imageDigest = "sha256:6a9cf7a29f6a4b85889021239e1e950c7c422a723a002e800fce528ca5eb4467";
    sha256 = "sha256-TBml6m6Vt++RK53uqAjFA9pm2CDOKVGl8yRORZnmZNs=";
    finalImageName = "ghcr.io/winters27/octo";
    finalImageTag = "2026.12.02";
    os = "linux";
    arch = "amd64";
  };
  yt-dlp-shim = dockerTools.pullImage {
    imageName = "ghcr.io/winters27/octo-yt-dlp-shim";
    imageDigest = "sha256:8e2b9afaf7ef2653bb95b66b937d6428cf185a273e5321818eaece1908482fe5";
    sha256 = "sha256-U+/VoegLY2tLLBzlUyoFXNjVj8sZVHktpPPjiw8ZVmM=";
    finalImageName = "ghcr.io/winters27/octo-yt-dlp-shim";
    finalImageTag = "2026.12.02";
    os = "linux";
    arch = "amd64";
  };
}
