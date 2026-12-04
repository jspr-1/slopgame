# Handoff to the Blender / Godot agent

Read the root project README and inspect the current scenes, world generation, player controller and interaction code before implementation. The repository README describes a first-person 1–4 player Godot village prototype, procedural primitive geometry and a Town Hall desk dashboard. Verify the current implementation rather than assuming these descriptions are exhaustive.

Use the local brief and moodboard as creative input. Start with a compact blockout and inspect it from the actual first-person camera. Explore and refine independently. Prefer reusable geometry and materials when useful, but do not impose arbitrary polygon budgets or dimensions. Choose export/import settings appropriate to the existing Godot project (GLB is a candidate). Test collisions, player movement, interaction reach, lighting at day and night, and performance. Preserve the existing desk/dashboard interaction and multiplayer behavior; visual replacement must not silently change simulation or networking.

Keep Blender source and production assets organized according to the project's conventions. Save preview renders and implementation notes alongside the relevant design entry. This library itself does not change game code. Any implementation is a separate task.

Suggested first task: inspect the existing Town Hall, block out the entrance and lobby, and design the mayor's office as a hero gameplay space. Use existing functionality as the anchor and keep the other buildings visually independent.