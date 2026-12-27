using UnrealBuildTool;

public class LelievletUnrealEditorTarget : TargetRules
{
	public LelievletUnrealEditorTarget(TargetInfo Target) : base(Target)
	{
		Type = TargetType.Editor;
		DefaultBuildSettings = BuildSettingsVersion.Latest;
		IncludeOrderVersion = EngineIncludeOrderVersion.Latest;
		ExtraModuleNames.AddRange(new string[] { "LelievletUnreal", "LelievletLaadscherm" });
	}
}
