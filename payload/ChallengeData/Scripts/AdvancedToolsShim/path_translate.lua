-- Path translation for Advanced Tools mod scripts when loaded outside UGC context.
-- The mod's scripts use $CONTENT_DATA which only resolves when the mod is active UGC.
-- In Challenge mode the mod isn't loaded as UGC, so we redirect $CONTENT_DATA references.
--
-- Two destinations are needed:
--   * .rend files reference $CONTENT_DATA internally for their .dae/.fbx meshes,
--     and that lookup happens in the C++ engine (no Lua hook can intercept it),
--     so we point at PATCHED copies of the .rend files that already have their
--     $CONTENT_DATA strings rewritten.
--   * Everything else (Lua scripts, .layout files, etc.) goes via the junction
--     to the live mod folder.

if not __AdvancedToolsShimInstalled then
	__AdvancedToolsShimInstalled = true

	local MOD_ROOT      = "$CHALLENGE_DATA/Scripts/AdvancedTools"
	local PATCHED_TOOLS = "$CHALLENGE_DATA/Tools/AdvancedTools_Patched"

	local function translate( path )
		if type( path ) ~= "string" then return path end
		-- .rend files need to be served from the patched folder so their internal
		-- $CONTENT_DATA mesh references resolve correctly.
		if path:sub( -5 ) == ".rend" then
			local replaced = path:gsub( "%$CONTENT_DATA/Tools/", PATCHED_TOOLS .. "/" )
			if replaced ~= path then return replaced end
		end
		-- Default: everything else points at the live mod via the junction.
		return ( path:gsub( "%$CONTENT_DATA", MOD_ROOT ) )
	end

	local oldDofile = dofile
	dofile = function( path )
		return oldDofile( translate( path ) )
	end

	if sm and sm.tool and sm.tool.preloadRenderables then
		local oldPreload = sm.tool.preloadRenderables
		sm.tool.preloadRenderables = function( list )
			if type( list ) == "table" then
				for i, v in ipairs( list ) do list[i] = translate( v ) end
			end
			return oldPreload( list )
		end
	end

	if sm and sm.gui and sm.gui.createGuiFromLayout then
		local oldCreateGui = sm.gui.createGuiFromLayout
		sm.gui.createGuiFromLayout = function( path, ... )
			return oldCreateGui( translate( path ), ... )
		end
	end

	if sm and sm.effect and sm.effect.createEffect then
		local oldCreateEffect = sm.effect.createEffect
		sm.effect.createEffect = function( name, ... )
			if type( name ) == "string" and name:find( "%$CONTENT_DATA" ) then
				name = translate( name )
			end
			return oldCreateEffect( name, ... )
		end
	end
end
