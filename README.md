# KickMethod-PrisonLife

> independent research into prison life's AC, physics replication and network ownership.

<img width="1917" height="975" alt="Screenshot" src="https://github.com/user-attachments/assets/9a825ba3-3c05-40c3-a346-8d205cdd077c" />

---

## Background

so the prison life kick method has been going around for almost a year now and theres been 3 major commercial hubs taking advantage of it:

- **KX Admin**
- **MOK Admin**
- **Herkle Admin**

*triple hub triple slop lmao.*

after v3rm shut down i pretty much left roblox exploiting and only came back recently. i got into some beef with a random exploiter using paid KX who ended up kicking me from the server but before getting disconnected i noticed some weird vehicle behavior and recognized an animation from infinite yield. naturally i got curious and started looking into it myself.

## Technical Findings

i started investigating the AC behavior around IY's `bang` and `jerk off` animations, vehicle assemblies, `SeatWelds` and network ownership. what interested me was why the AC appeared to kick someone other than the person responsible for the suspicious activity.

initially i thought there was some vulnerable kick remote but that doesnt appear to be the case. the issue seems to be how the AC handles replicated state and attributes violations to clients.

### Research & Contributions

if anyone wants to contribute to the research feel free to document your findings regarding physics replication, animation states, vehicle assemblies and network ownership in authorized test environments.

<details>
<summary><strong>Research Utility — Character State Logger</strong></summary>

<br>

A passive observation utility for monitoring character state transitions, seating events and animation activity during controlled Studio testing.

```lua
local Players = game:GetService("Players")
local RS = game:GetService("RunService")

if not RS:IsStudio() or not RS:IsClient() then return end

local lp = Players.LocalPlayer

local function monitor(char)
    local hum = char:WaitForChild("Humanoid")
    local animator = hum:WaitForChild("Animator")

    hum.Seated:Connect(function(seated)
        print("[Seat]", seated, os.clock())
    end)

    hum.StateChanged:Connect(function(old, new)
        print("[State]", old.Name, new.Name, os.clock())
    end)

    animator.AnimationPlayed:Connect(function(track)
        print("[Animation]", track.Name, os.clock())
    end)
end

lp.CharacterAdded:Connect(monitor)

if lp.Character then
    task.spawn(monitor, lp.Character)
end
```

This utility is strictly observational and does not modify character states or interfere with other players.

</details>

**Contributions are welcome:**

- Documented observations
- Replication analysis
- Technical explanations
- Relevant logs and measurements

feel free to open an issue or pull request with your findings.

## Implementation

anyways i ended up writing my own implementation and comparing it with the ones these hubs have been selling for almost a year and holy fuck bro.

arbitrary delays, hardcoded constants, unnecessary operations and barely any documented performance measurements.

my approach involved:

- `Vector3` calculations
- `CFrame` transformations
- Spatial geometry
- Event handling
- Character state management

none of this is exceptionally advanced mathematics btw which makes the state of their implementations even funnier.

## Commercial Hubs

these self-proclaimed luau developers have apparently spent the past year selling scripts without demonstrating that they understand the engineering behind them.

**idc if you use AI but at least understand what the fuck youre selling before charging people $30 for it.**

and then theres the whole situation with paid hub users allegedly being able to abuse free users. imagine selling people protection against other users of the same hub. genuinely ridiculous business model.

after i released my earlier implementation i deliberately left some distinctive code in there to see if it would appear somewhere else and sure enough i started noticing familiar shit in scripts circulating under MOK and KX. ill let the community draw its own conclusions about that.

as for the `AntiKick` and `AntiFling` scripts, client-side protection doesnt magically resolve incorrect serverside enforcement. if the problem is with the AC itself then putting AntiKick on your GUI doesnt fix the underlying vulnerability.

## Final Remarks

btw i never claimed to be the first person who discovered the bang method. i investigated the relationship between the existing method and other animation-related AC behavior independently. im not particularly interested in fighting over who discovered what first in a lego game.

the whole reason im documenting this is because aesthetical finally started updating prison life again and hopefully he patches the underlying vuln. im not tryna get fame from the exploiting community or establish another script hub.

**if these guys lose their little lego monopolies after a single update then so be it lmao.**

---

> [!NOTE]
> **Personal note:** i only used AI to help with some code cleanup and error handling, the rest was written by me ive personally tested and modified the entire script so dw you're not running some random unknown ai slop <3

*— MadScientist*
