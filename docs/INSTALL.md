# Play the game (Windows)

**[Download the game](https://github.com/BG2bg2bg2/Gerlach/releases/download/dino-stable/DinoSpaceGame.zip)** (about 60 MB, always the newest stable version)

1. **Unzip it.** Right-click the downloaded file and choose **Extract All**. Put the folder somewhere you like, for example in Documents. *Not* in "Program Files", because the game could not update itself there.
2. **Start it.** Open the folder and double-click **DinoSpaceGame.exe**. Nothing gets installed.
3. **If Windows says "Windows protected your PC":** click **More info**, then **Run anyway**. Windows says this about every program it does not know yet. Only do this with a copy you got from this page.
4. **Make a world.** Type a name, click **New world**, then **Play the selected world alone**.

Too slow? Press **Esc** and choose **Graphics: low**.

## What you need

- Windows 10 or 11, 64-bit
- A graphics card that can do Vulkan, which most from the last ten years can. We are aiming for a Ryzen 5600G without an extra graphics card, but have not tested one yet
- About 500 MB of space

## First steps

Pick up berries and stones on the beach with **E**. Press **Tab** to craft a hatchet, chop a tree, make a spear, and walk inland. All keys are shown on the left side; **H** hides them. More tips are in `READ-ME-FIRST.txt` next to the game.

## Play together

You both need the same version; the start menu shows it. One of you clicks **Host the selected world**. The address shows in the top left corner. The other one types it in and clicks **Join**. This works in the same home network. Over the internet you need a free VPN such as Tailscale, or an open port 24565 (UDP). We have not tested playing over the internet much.

## Updates

The game looks for a new **stable** version when it starts, gets it quietly, and uses it the next time you start. If a version would make your saved worlds unusable, it asks first. To stop updates, start it with `-- --no_update`.

## Your saved worlds

They are in `%APPDATA%\DinoSpaceGame`, not in the game folder. Copy that folder to make a backup.

## Remove the game

Delete the game folder. To delete your worlds too, delete `%APPDATA%\DinoSpaceGame`.

## Something does not work?

Write it in [Issues](https://github.com/BG2bg2bg2/Gerlach/issues), with your version number and a picture if you can.

*This is an early test version of a hobby project. All older versions: [Releases](https://github.com/BG2bg2bg2/Gerlach/releases).*
