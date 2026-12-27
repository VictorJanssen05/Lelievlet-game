using System.IO;
using UnrealBuildTool;

public class LelievletUnreal : ModuleRules
{
	public LelievletUnreal(ReadOnlyTargetRules Target) : base(Target)
	{
		// De zeilkern is gewone C++ die ook zonder Unreal bouwt: elk bestand los, zonder de verzamelheaders van Unreal.
		PCHUsage = PCHUsageMode.NoPCHs;
		bUseUnity = false;
		PublicDependencyModuleNames.AddRange(new string[] { "Core", "CoreUObject", "Engine", "EngineSettings", "ImageCore", "ApplicationCore", "InputCore", "RHI", "RenderCore", "ProceduralMeshComponent", "LelievletLaadscherm", "Slate", "SlateCore", "HTTP", "Json" });
		PublicIncludePaths.Add(Path.GetFullPath(Path.Combine(ModuleDirectory, "../../../zeilkern/spel")));
		PrivateIncludePaths.Add(Path.GetFullPath(Path.Combine(ModuleDirectory, "../../../zeilkern/net/enet/include")));      // samen zeilen
		if (Target.Platform == UnrealTargetPlatform.Win64) PublicSystemLibraries.AddRange(new string[] { "ws2_32.lib", "winmm.lib", "iphlpapi.lib" });
	}
}
