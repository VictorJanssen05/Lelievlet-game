using System.IO;
using UnrealBuildTool;

public class LelievletUnreal : ModuleRules
{
	public LelievletUnreal(ReadOnlyTargetRules Target) : base(Target)
	{
		// De zeilkern is gewone C++ die ook zonder Unreal bouwt: elk bestand los, zonder de verzamelheaders van Unreal.
		PCHUsage = PCHUsageMode.NoPCHs;
		bUseUnity = false;
		PublicDependencyModuleNames.AddRange(new string[] { "Core", "CoreUObject", "Engine", "ApplicationCore", "InputCore", "RHI", "RenderCore", "ProceduralMeshComponent", "Slate", "SlateCore" });
		PublicIncludePaths.Add(Path.GetFullPath(Path.Combine(ModuleDirectory, "../../../zeilkern/spel")));
	}
}
