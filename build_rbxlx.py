"""
build_rbxlx.py
Generates:
  1. BladeArena.rbxlx        - Direct-open Roblox Studio XML place file
  2. STUDIO_INSTALLER.luau   - One-paste Command Bar installer for any blank Studio place

Run: python build_rbxlx.py
"""

from pathlib import Path
from xml.sax.saxutils import escape
import uuid

ROOT = Path(__file__).parent
SRC = ROOT / "src"


def make_ref() -> str:
    return "RBX" + uuid.uuid4().hex.upper()


def read_luau(rel_path: str) -> str:
    return (SRC / rel_path).read_text(encoding="utf-8")


def lua_long_string(text: str) -> str:
    """Wrap arbitrary text in a valid Lua long bracket string [=*[ ... ]=*]."""
    eq = ""
    while f"]{eq}]" in text:
        eq += "="
    return f"[{eq}[\n{text}]{eq}]"


def xml_protected(text: str) -> str:
    """Safely wrap Lua source in XML ProtectedString."""
    # Escape standard XML characters (<, >, &) which Roblox Studio parses cleanly inside <ProtectedString>.
    return escape(text)


def script_item(class_name: str, name: str, source: str, run_context: int | None = None) -> str:
    ref = make_ref()
    extra = ""
    if class_name in ("Script", "LocalScript"):
        extra += '\n\t\t\t\t<bool name="Disabled">false</bool>'
    if class_name == "Script" and run_context is not None:
        extra += f'\n\t\t\t\t<token name="RunContext">{run_context}</token>'
    return f"""<Item class="{class_name}" referent="{ref}">
\t\t\t<Properties>
\t\t\t\t<string name="Name">{escape(name)}</string>{extra}
\t\t\t\t<ProtectedString name="Source">{xml_protected(source)}</ProtectedString>
\t\t\t</Properties>
\t\t</Item>"""


def build_rbxlx() -> Path:
    game_config = read_luau("ReplicatedStorage/Shared/GameConfig.luau")
    weapon_builder = read_luau("ReplicatedStorage/Shared/WeaponBuilder.luau")
    arena_builder = read_luau("ServerScriptService/ArenaBuilder.luau")
    combat_server = read_luau("ServerScriptService/CombatServer.luau")
    hud_controller = read_luau("StarterPlayer/StarterPlayerScripts/HudController.luau")
    combat_client = read_luau("StarterPlayer/StarterPlayerScripts/CombatClient.luau")

    # Note: Preview SpawnLocation + Baseplate let Studio's viewport look grounded before hitting Play;
    # ArenaBuilder replaces/hides the Baseplate and spawns the full floating glowing stadium at runtime.
    xml = f"""<?xml version="1.0" encoding="utf-8"?>
<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" xsi:noNamespaceSchemaLocation="http://www.roblox.com/roblox.xsd" version="4">
\t<External>null</External>
\t<External>nil</External>
\t<Item class="Workspace" referent="{make_ref()}">
\t\t<Properties>
\t\t\t<string name="Name">Workspace</string>
\t\t\t<bool name="FilteringEnabled">true</bool>
\t\t\t<float name="Gravity">196.199997</float>
\t\t\t<bool name="StreamingEnabled">false</bool>
\t\t</Properties>
\t\t<Item class="Part" referent="{make_ref()}">
\t\t\t<Properties>
\t\t\t\t<string name="Name">Baseplate</string>
\t\t\t\t<bool name="Anchored">true</bool>
\t\t\t\t<CoordinateFrame name="CFrame">
\t\t\t\t\t<X>0</X>
\t\t\t\t\t<Y>-3</Y>
\t\t\t\t\t<Z>0</Z>
\t\t\t\t\t<R00>1</R00><R01>0</R01><R02>0</R02>
\t\t\t\t\t<R10>0</R10><R11>1</R11><R12>0</R12>
\t\t\t\t\t<R20>0</R20><R21>0</R21><R22>1</R22>
\t\t\t\t</CoordinateFrame>
\t\t\t\t<Color3uint8 name="Color3uint8">4279771434</Color3uint8>
\t\t\t\t<token name="Material">272</token>
\t\t\t\t<Vector3 name="size">
\t\t\t\t\t<X>200</X>
\t\t\t\t\t<Y>6</Y>
\t\t\t\t\t<Z>200</Z>
\t\t\t\t</Vector3>
\t\t\t</Properties>
\t\t</Item>
\t\t<Item class="SpawnLocation" referent="{make_ref()}">
\t\t\t<Properties>
\t\t\t\t<string name="Name">PreviewSpawn</string>
\t\t\t\t<bool name="Anchored">true</bool>
\t\t\t\t<bool name="Neutral">true</bool>
\t\t\t\t<int name="Duration">0</int>
\t\t\t\t<CoordinateFrame name="CFrame">
\t\t\t\t\t<X>0</X>
\t\t\t\t\t<Y>0.5</Y>
\t\t\t\t\t<Z>24</Z>
\t\t\t\t\t<R00>1</R00><R01>0</R01><R02>0</R02>
\t\t\t\t\t<R10>0</R10><R11>1</R11><R12>0</R12>
\t\t\t\t\t<R20>0</R20><R21>0</R21><R22>1</R22>
\t\t\t\t</CoordinateFrame>
\t\t\t\t<Color3uint8 name="Color3uint8">4281157206</Color3uint8>
\t\t\t\t<Vector3 name="size">
\t\t\t\t\t<X>10</X>
\t\t\t\t\t<Y>1</Y>
\t\t\t\t\t<Z>10</Z>
\t\t\t\t</Vector3>
\t\t\t</Properties>
\t\t</Item>
\t</Item>
\t<Item class="Players" referent="{make_ref()}">
\t\t<Properties>
\t\t\t<string name="Name">Players</string>
\t\t\t<bool name="CharacterAutoLoads">true</bool>
\t\t\t<int name="MaxPlayersInternal">16</int>
\t\t\t<float name="RespawnTime">3</float>
\t\t</Properties>
\t</Item>
\t<Item class="Lighting" referent="{make_ref()}">
\t\t<Properties>
\t\t\t<string name="Name">Lighting</string>
\t\t\t<float name="Brightness">2.4</float>
\t\t\t<float name="ClockTime">18.8</float>
\t\t\t<token name="Technology">3</token>
\t\t\t<Color3 name="Ambient">
\t\t\t\t<R>0.227</R><G>0.275</G><B>0.376</B>
\t\t\t</Color3>
\t\t\t<Color3 name="OutdoorAmbient">
\t\t\t\t<R>0.314</R><G>0.376</G><B>0.51</B>
\t\t\t</Color3>
\t\t</Properties>
\t</Item>
\t<Item class="ReplicatedStorage" referent="{make_ref()}">
\t\t<Properties>
\t\t\t<string name="Name">ReplicatedStorage</string>
\t\t</Properties>
\t\t<Item class="Folder" referent="{make_ref()}">
\t\t\t<Properties>
\t\t\t\t<string name="Name">Shared</string>
\t\t\t</Properties>
\t\t\t{script_item("ModuleScript", "GameConfig", game_config)}
\t\t\t{script_item("ModuleScript", "WeaponBuilder", weapon_builder)}
\t\t</Item>
\t\t<Item class="Folder" referent="{make_ref()}">
\t\t\t<Properties>
\t\t\t\t<string name="Name">BladeArenaRemotes</string>
\t\t\t</Properties>
\t\t\t<Item class="RemoteEvent" referent="{make_ref()}">
\t\t\t\t<Properties>
\t\t\t\t\t<string name="Name">CombatAction</string>
\t\t\t\t</Properties>
\t\t\t</Item>
\t\t\t<Item class="RemoteEvent" referent="{make_ref()}">
\t\t\t\t<Properties>
\t\t\t\t\t<string name="Name">CombatFX</string>
\t\t\t\t</Properties>
\t\t\t</Item>
\t\t\t<Item class="RemoteEvent" referent="{make_ref()}">
\t\t\t\t<Properties>
\t\t\t\t\t<string name="Name">HudState</string>
\t\t\t\t</Properties>
\t\t\t</Item>
\t\t</Item>
\t</Item>
\t<Item class="ServerScriptService" referent="{make_ref()}">
\t\t<Properties>
\t\t\t<string name="Name">ServerScriptService</string>
\t\t</Properties>
\t\t{script_item("ModuleScript", "ArenaBuilder", arena_builder)}
\t\t{script_item("Script", "CombatServer", combat_server, run_context=0)}
\t</Item>
\t<Item class="StarterPlayer" referent="{make_ref()}">
\t\t<Properties>
\t\t\t<string name="Name">StarterPlayer</string>
\t\t\t<bool name="EnableMouseLockOption">true</bool>
\t\t</Properties>
\t\t<Item class="StarterPlayerScripts" referent="{make_ref()}">
\t\t\t<Properties>
\t\t\t\t<string name="Name">StarterPlayerScripts</string>
\t\t\t</Properties>
\t\t\t{script_item("ModuleScript", "HudController", hud_controller)}
\t\t\t{script_item("LocalScript", "CombatClient", combat_client)}
\t\t</Item>
\t</Item>
\t<Item class="StarterGui" referent="{make_ref()}">
\t\t<Properties>
\t\t\t<string name="Name">StarterGui</string>
\t\t\t<bool name="ResetPlayerGuiOnSpawn">false</bool>
\t\t</Properties>
\t</Item>
\t<Item class="SoundService" referent="{make_ref()}">
\t\t<Properties>
\t\t\t<string name="Name">SoundService</string>
\t\t</Properties>
\t</Item>
</roblox>
"""

    out_path = ROOT / "BladeArena.rbxlx"
    out_path.write_text(xml, encoding="utf-8")
    return out_path


def build_installer() -> Path:
    entries = [
        ("ReplicatedStorage", "Shared", "ModuleScript", "GameConfig", "ReplicatedStorage/Shared/GameConfig.luau"),
        ("ReplicatedStorage", "Shared", "ModuleScript", "WeaponBuilder", "ReplicatedStorage/Shared/WeaponBuilder.luau"),
        ("ServerScriptService", None, "ModuleScript", "ArenaBuilder", "ServerScriptService/ArenaBuilder.luau"),
        ("ServerScriptService", None, "Script", "CombatServer", "ServerScriptService/CombatServer.luau"),
        ("StarterPlayerScripts", None, "ModuleScript", "HudController", "StarterPlayer/StarterPlayerScripts/HudController.luau"),
        ("StarterPlayerScripts", None, "LocalScript", "CombatClient", "StarterPlayer/StarterPlayerScripts/CombatClient.luau"),
    ]

    lines = [
        "-- Blade Arena One-Paste Studio Installer",
        "-- Paste this entire file into Roblox Studio -> View -> Command Bar and press Enter.",
        "local RS = game:GetService('ReplicatedStorage')",
        "local SSS = game:GetService('ServerScriptService')",
        "local SPS = game:GetService('StarterPlayer'):WaitForChild('StarterPlayerScripts')",
        "local Players = game:GetService('Players')",
        "Players.RespawnTime = 3",
        "",
        "local function getOrCreateFolder(parent, name)",
        "\tlocal f = parent:FindFirstChild(name)",
        "\tif not f then",
        "\t\tf = Instance.new('Folder')",
        "\t\tf.Name = name",
        "\t\tf.Parent = parent",
        "\tend",
        "\treturn f",
        "end",
        "",
        "local function setScript(parent, className, name, source)",
        "\tlocal old = parent:FindFirstChild(name)",
        "\tif old then old:Destroy() end",
        "\tlocal s = Instance.new(className)",
        "\ts.Name = name",
        "\ts.Source = source",
        "\ts.Parent = parent",
        "\treturn s",
        "end",
        "",
        "local sharedFolder = getOrCreateFolder(RS, 'Shared')",
        "local remotesFolder = getOrCreateFolder(RS, 'BladeArenaRemotes')",
        "for _, evName in ipairs({'CombatAction', 'CombatFX', 'HudState'}) do",
        "\tif not remotesFolder:FindFirstChild(evName) then",
        "\t\tlocal ev = Instance.new('RemoteEvent')",
        "\t\tev.Name = evName",
        "\t\tev.Parent = remotesFolder",
        "\tend",
        "end",
        "",
    ]

    for service, subfolder, class_name, name, rel_path in entries:
        src = read_luau(rel_path)
        if service == "ReplicatedStorage" and subfolder == "Shared":
            parent_expr = "sharedFolder"
        elif service == "ServerScriptService":
            parent_expr = "SSS"
        else:
            parent_expr = "SPS"
        lines.append(f"setScript({parent_expr}, '{class_name}', '{name}', {lua_long_string(src)})")
        lines.append("")

    lines.append("print('[Blade Arena] Installed successfully! Click Play to fight!')")

    out_path = ROOT / "STUDIO_INSTALLER.luau"
    out_path.write_text("\n".join(lines), encoding="utf-8")
    return out_path


if __name__ == "__main__":
    rbxlx = build_rbxlx()
    installer = build_installer()
    print(f"Generated {rbxlx.name} ({rbxlx.stat().st_size:,} bytes)")
    print(f"Generated {installer.name} ({installer.stat().st_size:,} bytes)")
