using UnrealBuildTool;

public class LelievletUnrealTarget : TargetRules
{
	public LelievletUnrealTarget(TargetInfo Target) : base(Target)
	{
		Type = TargetType.Game;
		DefaultBuildSettings = BuildSettingsVersion.Latest;
		IncludeOrderVersion = EngineIncludeOrderVersion.Latest;
		ExtraModuleNames.AddRange(new string[] { "LelievletUnreal", "LelievletLaadscherm" });
	}
}
