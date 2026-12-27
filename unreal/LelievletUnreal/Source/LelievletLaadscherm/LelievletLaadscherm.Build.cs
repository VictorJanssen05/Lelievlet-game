using System.IO;
using UnrealBuildTool;

/// Het laadscherm staat los van het spel, omdat Unreal het al inlaadt voordat er een venster is (LoadingPhase in het .uproject).
public class LelievletLaadscherm : ModuleRules
{
	public LelievletLaadscherm(ReadOnlyTargetRules Target) : base(Target)
	{
		PCHUsage = PCHUsageMode.NoPCHs;
		bUseUnity = false;
		PublicDependencyModuleNames.AddRange(new string[] { "Core", "CoreUObject", "Engine", "ImageCore", "MoviePlayer", "RenderCore", "RHI", "Slate", "SlateCore" });
		PublicIncludePaths.Add(ModuleDirectory);
		PrivateIncludePaths.Add(Path.GetFullPath(Path.Combine(ModuleDirectory, "../../../zeilkern/spel")));      // alleen gebied.h
	}
}
