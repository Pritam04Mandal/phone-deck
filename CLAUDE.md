# Phone Deck

An Android phone becomes a Stream Deck-style button panel for Windows, Mac and Linux computers.
Owner: Pritam. Experienced with Flutter, NestJS, React, Podman and Linux administration.

## Status

- Requirements: agreed, see `docs/requirements.md`
- Design: complete, see `docs/design.md`, `design/screens/` and `design/prototypes/`
- Technical plan: proposed in `docs/technical-plan.md`. **Not explicitly approved.** The open point is Go for the computer service (the alternative offered was Node.js).
- Product code: not started. `reference/go-draft/` is an earlier experiment, not the product.

## Windows first

Pritam is developing on his Windows PC first. Windows is the first computer to support and test. Mac and Linux follow.

- Give commands for PowerShell, not bash, while he is on Windows.
- Keep all system-specific code in separate files so Mac and Linux can be added without rewriting.
- Keep the service compiling for Linux and Mac from phase 1 (`GOOS=linux`, `GOOS=darwin`), even before they are tested.

## How to work on this project

1. Before writing code, confirm the open questions at the end of `docs/technical-plan.md` with Pritam.
2. Build one phase at a time, in the order in the plan. Stop after each phase so he can test it on real devices. Do not start the next phase until he says so.
3. Match the designs. Look at the PNG for a screen before building it. Ask before changing a design decision.
4. Say plainly what was tested and where. Windows, Mac and real-phone behaviour must each be tested on the real thing.
5. Never give a chained `rm` command (`rm` joined to anything with `&&` or `;`). Deletion is always a separate command that he runs himself after checking the output. The same goes for `Remove-Item`, `del` and `rmdir`.

## Rules that must hold

- The phone sends a button ID, never a command. Commands are created and changed only on the computer.
- The phone may reorder buttons, choose a theme, and press buttons. Nothing else changes the computer's config.
- A button marked "needs a second tap" is enforced by the service, not only by the phone.
- Commands run as a program plus arguments, not through a shell string.
- Every phone has its own key and can be removed on its own.
- The Wi-Fi connection is encrypted and the phone checks the computer's certificate fingerprint.
- No database server, no cloud account, no telemetry.
- Follow system, Light and Dark work in both themes and in the desktop app.
- Respect Android's "Remove animations" setting.
