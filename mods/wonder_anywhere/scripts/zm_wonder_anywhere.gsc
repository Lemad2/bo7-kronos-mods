// Wonder Weapons Anywhere v2.4.1
// Each map's wonder weapon keeps its special attacks in a script that ships
// only with that map. Anywhere else the gun exists but those attacks don't.
// This rebuilds them with the game's own damage, range and timing values, and
// with effects that are loaded on every Zombies map (the real ones are not).
// A weapon is left alone wherever the game's own script for it is running.
//
// Kronos-compiled scripts lose weapons and call results kept in locals, and
// locals across waits, so all state is on self.wa_*, level.wa_* or job structs.
// Status: kronos\wonder_anywhere\state.json

#using scripts\common\callbacks;
#using scripts\common\utility;
#using scripts\common\trace;
#using scripts\common\values;
#using script_1a6a1f7bdb57d7ff;
#using script_6c2f6a14fa53759e;
#using script_5560f3066718e34c;
#using script_16ea1b94f0f381b3;
#using scripts\common\weapon;
#using scripts\asm\shared\mp\utility;
#using scripts\mp\loot\common_item_weapon;

#namespace zm_wonder_anywhere;

function private autoexec init()
{
    level callback::add( #"player_spawned", &on_spawned );
    level callback::add( #"on_ai_killed", &on_killed );
    level callback::add( "on_add_pap_attachments", &on_pap );
    level callback::add( "killed_body_cloned", &on_body );
    level callback::add( #"on_ai_damaged", &on_hurt );
    level callback::add( #"player_weapon_change", &on_weapon );
}

// ---------------------------------------------------------------- setup

function private on_spawned( params )
{
    if ( !isplayer( self ) || isbot( self ) || !utility::iszm() )
    {
        return;
    }

    if ( !isdefined( level.wa_ready ) )
    {
        level.wa_ready = 1;
        detect();
        load_effects();
    }

    self notify( #"wa_restart" );
    self thread watch_fired();
    self thread watch_missile();
    self thread watch_charge();
    self thread watch_melee();
    self thread watch_impact();
    self thread watch_heavy_melee();
    self thread watch_finisher();
    self thread watch_gauntlet();
    self thread watch_lgm_ammo();
    self.wa_gl_switch = undefined;
    self thread weapon_visuals();
    if ( level.wa_firefly )
        self thread gauntlet_switch();
    self thread jotunn_windup();
    self thread class_sundergat();
}

// 1 = the game's own script for the weapon is missing here, so we take over.
function private detect()
{
    level.wa_ruby = !utility::issharedfuncdefined( #"ww_ruby", #"hash_eacf089357dac29a" );
    level.wa_firefly = !utility::issharedfuncdefined( #"fireflyww", #"hash_dd255803bfe21f65" );
    level.wa_scarab = !utility::issharedfuncdefined( #"weap_scarabww", #"hash_6630991317bcc3af" );
    level.wa_locust = !utility::issharedfuncdefined( #"locust_ww", #"get_ww_charge" );

    level.wa_mantis = !utility::issharedfuncdefined( #"ww_mantis", #"hash_b3e97e9465134b1b" );
    level.wa_hornet = !isdefined( level.hornetww_settings );
    level.wa_uses = [];
    note( "handling_lgm1", level.wa_ruby );
    note( "handling_gauntlet", level.wa_firefly );
    note( "handling_scarab", level.wa_scarab );
    note( "handling_jotunn", level.wa_locust );

    note( "handling_sundergat", level.wa_mantis );
    note( "handling_hornet", level.wa_hornet );
    nengine_store_save( "wonder_anywhere", "state" );

    // like the real script: runs on each hit before the damage lands, so a hit
    // that kills still shows its effect
    if ( level.wa_mantis )
    {
        level zombie_utils::function_dfae6a5bd222c586( &sundergat_hit );
    }
}

function private note( key, value )
{
    nengine_store_set( "wonder_anywhere", key, value );
}

function private used( key )
{
    if ( !isdefined( level.wa_uses[ key ] ) )
    {
        level.wa_uses[ key ] = 0;
    }

    level.wa_uses[ key ]++;
    note( key, level.wa_uses[ key ] );

    // the first few uses are enough to see that it works; don't write a file per shot
    if ( level.wa_uses[ key ] <= 3 || level.wa_uses[ key ] % 200 == 0 )
    {
        nengine_store_save( "wonder_anywhere", "state" );
    }
}

// Every effect and model used here must be loaded on all Zombies maps AND be in
// the game's network name lists for them (ncs_particlesystem_*, ncs_mdl_*).
// Loaded but unlisted ones, like the saucer model of v1.2, draw nothing.
function private load_effects()
{
    level thread load_effect( "wa_ufo_glow", "vfx_sat_gameplay_zm_ww_rubyww_inspect_glow_red_sm" );
    level thread load_effect( "wa_ufo_hit", "vfx_sat_ins_mtx_ww_zrichtofen_ufo_abduct" );
    level thread load_effect( "wa_ufo_engine", "vfx_sat_ins_mtx_ww_zrichtofen_ufo_engine" );
    level thread load_effect( "wa_ufo_return", "vfx_sat_ins_mtx_ww_zrichtofen_ufo_return" );
    level thread load_effect( "wa_ufo_beam", "vfx_sat_gameplay_zm_battle_tethering_variant_beam_pink" );

    level thread load_effect( "wa_purge", "vfx_t10_gameplay_zm_weapons_fld_tesla_storm_shockwave" );
    level thread load_effect( "wa_soul", "vfx_t10_gameplay_zm_weapons_aat_cryofreeze_impact" );
    level thread load_effect( "wa_soul_beam", "vfx_sat_gameplay_zm_battle_tethering_variant_beam_blue" );

    level thread load_effect( "wa_spirit", "vfx_sat_ins_ww_hornet_spirit_cloud_base" );
    level thread load_effect( "wa_spirit_burst", "vfx_sat_ins_ww_hornet_spirit_cloud_burst" );
    level thread load_effect( "wa_spirit_hit", "vfx_sat_ins_ww_hornet_spirit_energy_burst" );
    level thread load_effect( "wa_cyclone_start", "vfx_sat_gameplay_zm_weapons_fld_wf_wild_fire_ball_explo" );
    level thread load_effect( "wa_cyclone_end", "vfx_sat_gameplay_zm_weapons_fld_wf_wild_fire_tornado_disperse" );
    level thread load_effect( "wa_fire_impact", "vfx_sat_gameplay_zm_weapons_fld_wf_wild_fire_zmb_imp" );
    level thread load_effect( "wa_frost_pap", "vfx_t10_gameplay_zm_weapons_aat_cryofreeze_impact" );
    level thread load_effect( "wa_recall", "vfx_t10_gameplay_zm_weapons_fld_dark_flare_beam_impact" );
}

function private load_effect( key, name )
{
    level._effect[ key ] = loadfxasset( name );
}

// Pack-a-Punch: swap in the upgraded parts the home map's script would add.
// params.var_f1614eef81f0bdd2 = part name -> variant, kept in step with the list.
function private on_pap( params )
{
    if ( !isdefined( level.wa_ready ) || !isdefined( params ) || !isdefined( params.weapon ) || !isdefined( params.weapon.basename ) || !isdefined( params.attachments ) || !isdefined( params.var_f1614eef81f0bdd2 ) )
    {
        return;
    }

    if ( level.wa_ruby && params.weapon.basename == "sat_ww_ruby_zm" )
    {
        swap_part( params, "sat_rec_ww_ruby", "sat_rec_ww_ruby_pap" );
    }
    else if ( level.wa_scarab && params.weapon.basename == "sat_ww_scarab_zm" )
    {
        swap_part( params, "sat_rec_ww_scarab", "sat_rec_ww_scarab_pap" );
    }
    else if ( level.wa_firefly && params.weapon.basename == "sat_ww_firefly_zm" )
    {
        swap_part( params, "sat_rec_ww_firefly", "sat_rec_ww_firefly_pap" );

        // the alternate fire that blows up planted spikes
        if ( params.weapon canuseattachment( "sat_zm_ww_firefly_ub" ) && !arraycontains( params.attachments, "sat_zm_ww_firefly_ub" ) )
        {
            params.attachments[ params.attachments.size ] = "sat_zm_ww_firefly_ub";
            params.var_f1614eef81f0bdd2[ "sat_zm_ww_firefly_ub" ] = 0;
        }
    }
}

function private swap_part( params, from, to )
{
    if ( !params.weapon canuseattachment( to ) )
    {
        return;
    }

    level.wa_sp_i = 0;

    while ( level.wa_sp_i < params.attachments.size )
    {
        if ( isdefined( params.attachments[ level.wa_sp_i ] ) && params.attachments[ level.wa_sp_i ] == from )
        {
            params.attachments[ level.wa_sp_i ] = to;
            params.var_f1614eef81f0bdd2[ to ] = params.var_f1614eef81f0bdd2[ from ];
            params.var_f1614eef81f0bdd2[ from ] = undefined;
            return;
        }

        level.wa_sp_i++;
    }
}

// ---------------------------------------------------------------- death looks
// Zombies on every map carry the real death effects of these weapons; only the
// home map's script switches them on. self = the zombie, params.body = corpse.

function private on_body( params )
{
    if ( !isdefined( level.wa_ready ) || !isdefined( params ) || !isdefined( params.body ) || !isdefined( params.objweapon ) || !isdefined( params.objweapon.basename ) || !isplayer( params.eattacker ) )
    {
        return;
    }

    level.wa_body = params.body;
    level.wa_body_gun = params.objweapon.basename;
    level.wa_gun = params.objweapon;

    if ( level.wa_ruby && level.wa_body_gun == "sat_ww_ruby_zm" )
    {
        if ( is_pap( params.eattacker, params.objweapon ) )
        {
            level.wa_body show( "glow_fade_away_pap", "on" );
            level.wa_body show( "reveal_death_red_glow", "reveal_death_red_glow" );
        }
        else
        {
            level.wa_body show( "glow_fade_away", "on" );
            level.wa_body show( "reveal_death_blue_glow", "reveal_death_blue_glow" );
        }

        used( "deaths_lgm1" );
    }
    else if ( level.wa_hornet && level.wa_body_gun == "sat_ww_hornet_zm" )
    {
        if ( is_pap( params.eattacker, params.objweapon ) )
        {
            level.wa_body show( "dissipate_purple_pap", "on" );
        }
        else
        {
            level.wa_body show( "dissipate_purple", "on" );
        }

        level.wa_body show( "reveal_death_purple_glow", "reveal_death_purple_glow" );
        used( "deaths_hornet" );
        self hornet_cat( level.wa_body );
    }
    else if ( level.wa_locust && ( level.wa_body_gun == "sat_ww_locust_zm" || level.wa_body_gun == "sat_ww_locust_fireball" ) )
    {
        if ( is_pap( params.eattacker, params.eattacker.currentweapon ) )
        {
            level.wa_body show( "burned_locust_ww_pap", "burned_dead" );
        }
        else
        {
            level.wa_body show( "burned_locust_ww", "burned_dead" );
        }

        used( "deaths_jotunn" );
    }
    else if ( level.wa_scarab && level.wa_body_gun == "sat_ww_scarab_zm" && isdefined( params.smeansofdeath ) && params.smeansofdeath == "MOD_SPECIAL_KILL" )
    {
        level.wa_body show( "burned", "burned_on" );
        level.wa_body thread burn_out();
        used( "deaths_scarab" );
    }
    else if ( level.wa_mantis && is_sundergat() && ( !isdefined( params.smeansofdeath ) || params.smeansofdeath != "MOD_MELEE" ) )
    {
        level.wa_body show( "ww_mantis2_soul_impact", "on" );
        level.wa_body show( "reveal_death_blue_glow", "reveal_death_blue_glow" );
        used( "deaths_sundergat" );
    }
}

// self = an entity with a scriptable; does nothing if it lacks that part
function private show( part, state )
{
    self.wa_shown = self utility::function_32b24db3127bff40( part, state );
    return self.wa_shown;
}

function private burn_out()
{
    self endon( #"corpse_deleted" );
    wait 3;

    if ( isdefined( self ) )
    {
        self show( "burned", "burned_dead" );
    }
}

function private is_pap( owner, weapon )
{
    level.wa_pap = 0;

    if ( isdefined( owner ) && isdefined( weapon ) && utility::issharedfuncdefined( #"zombie", #"get_pap_level" ) )
    {
        level.wa_pap = owner utility::callsharedfunc( #"zombie", #"get_pap_level", weapon );
    }

    return isdefined( level.wa_pap ) && level.wa_pap > 0;
}

// ---------------------------------------------------------------- helpers

function private holds( basename )
{
    return isalive( self ) && isdefined( self.currentweapon ) && isdefined( self.currentweapon.basename ) && self.currentweapon.basename == basename;
}

function private fx_at( key, pos )
{
    if ( isdefined( level._effect[ key ] ) && isdefined( pos ) )
    {
        playfx( level._effect[ key ], pos );
    }
}

// self = a tag_origin entity
function private fx_follow( key )
{
    waitframe();

    if ( isdefined( self ) && isdefined( level._effect[ key ] ) )
    {
        playfxontag( level._effect[ key ], self, "tag_origin" );
    }
}

// For effects that may loop: plays at pos and is gone after secs.
function private fx_timed( key, pos, secs )
{
    if ( !isdefined( pos ) )
    {
        return;
    }

    level.wa_ft = spawnstruct();
    level.wa_ft.key = key;
    level.wa_ft.pos = pos;
    level.wa_ft.secs = secs;
    level.wa_ft thread fx_timed_run();
}

function private fx_timed_run()
{
    level endon( #"game_ended" );
    self.ent = spawn( "script_model", self.pos );

    if ( !isdefined( self.ent ) )
    {
        return;
    }

    self.ent setmodel( "tag_origin" );
    self.ent thread fx_follow( self.key );
    wait self.secs;

    if ( isdefined( self.ent ) )
    {
        self.ent delete();
    }
}

function private can_hurt( ai, owner )
{
    if ( !isdefined( ai ) || !isdefined( owner ) || !isalive( ai ) || ai.team == owner.team || isdefined( ai.wa_spin ) )
    {
        return 0;
    }

    if ( utility::issharedfuncdefined( #"zm", #"hash_8e5cbc74839b479b" ) )
    {
        if ( !level [[ utility::getsharedfunc( #"zm", #"hash_8e5cbc74839b479b" ) ]]( owner, ai ) )
        {
            return 0;
        }
    }

    return 1;
}

// self = the enemy
function private chest()
{
    if ( self tagexists( "j_spine4" ) )
    {
        return self gettagorigin( "j_spine4" );
    }

    return self getcentroid();
}

// Hurts every enemy within r of pos. No waits inside. Returns the number hit.
function private hurt_radius( owner, pos, r, amount, mod, weapon )
{
    level.wa_hr_list = getaiarrayinradius( pos, r );
    level.wa_hr_i = 0;
    level.wa_hr_n = 0;

    while ( isdefined( level.wa_hr_list ) && level.wa_hr_i < level.wa_hr_list.size )
    {
        level.wa_hr_ai = level.wa_hr_list[ level.wa_hr_i ];
        level.wa_hr_i++;

        if ( can_hurt( level.wa_hr_ai, owner ) )
        {
            level.wa_hr_n++;
            level.wa_hr_ai dodamage( amount, level.wa_hr_ai chest(), owner, owner, mod, weapon, "torso_upper" );
        }
    }

    return level.wa_hr_n;
}

// self = the enemy
function private knock_down( from )
{
    if ( isagent( self ) && isalive( self ) && isdefined( self.aicategory ) && self.aicategory == "normal" && !self zombie_knockdown::function_19d6107cb6bdff5c() )
    {
        self zombie_knockdown::knockdown_ai( from );
    }
}

// Hurts enemies whose body is within r of the line a-b, up to limit of them.
function private hurt_line( owner, a, b, r, amount, mod, weapon, limit )
{
    level.wa_hl_len = distance( a, b );

    if ( level.wa_hl_len < 1 )
    {
        return 0;
    }

    level.wa_hl_dir = vectornormalize( b - a );
    level.wa_hl_list = getaiarrayinradius( a, level.wa_hl_len + 64 );
    level.wa_hl_i = 0;
    level.wa_hl_n = 0;

    while ( isdefined( level.wa_hl_list ) && level.wa_hl_i < level.wa_hl_list.size && level.wa_hl_n < limit )
    {
        level.wa_hl_ai = level.wa_hl_list[ level.wa_hl_i ];
        level.wa_hl_i++;

        if ( !can_hurt( level.wa_hl_ai, owner ) || ( isdefined( level.wa_hl_skip ) && level.wa_hl_skip == level.wa_hl_ai ) )
        {
            continue;
        }

        level.wa_hl_pos = level.wa_hl_ai chest();
        level.wa_hl_along = vectordot( level.wa_hl_pos - a, level.wa_hl_dir );

        if ( level.wa_hl_along < 0 || level.wa_hl_along > level.wa_hl_len + 16 )
        {
            continue;
        }

        if ( distance( level.wa_hl_pos, a + level.wa_hl_dir * level.wa_hl_along ) > r )
        {
            continue;
        }

        level.wa_hl_n++;
        level.wa_hl_ai dodamage( amount, level.wa_hl_pos, owner, owner, mod, weapon, "torso_upper" );
    }

    return level.wa_hl_n;
}

// Shared player parts are independent of the map-specific world models.
function private weapon_visuals()
{
    level endon( #"game_ended" );
    self endon( #"disconnect" );
    self endon( #"wa_restart" );
    self clear_visuals();

    while ( true )
    {
        wait 0.05;
        if ( !isalive( self ) || !isdefined( self.currentweapon ) )
        {
            self clear_visuals();
            continue;
        }

        if ( isdefined( self.wa_gl_switch ) && self holds( "sat_ww_firefly_zm" ) )
            continue;
        if ( !isdefined( self.wa_visual_gun ) || self.wa_visual_gun != self.currentweapon )
        {
            self clear_visuals();
            self.wa_visual_gun = self.currentweapon;
            if ( !self holds( "sat_ww_ruby_zm" ) && !self holds( "sat_ww_firefly_zm" ) && !self holds( "sat_ww_hornet_zm" ) && !self holds( "sat_ww_scarab_zm" ) && !self holds( "sat_ww_locust_zm" ) )
                continue;
            self.wa_visual_tail = "";
            if ( is_pap( self, self.currentweapon ) )
            {
                self.wa_visual_tail = "_pap";
            }

            if ( level.wa_ruby && self holds( "sat_ww_ruby_zm" ) )
                self.wa_ambient = "ww_ruby_ambient";
            else if ( level.wa_firefly && self holds( "sat_ww_firefly_zm" ) )
                self.wa_ambient = "fireflyww_ambient";
            else if ( level.wa_hornet && self holds( "sat_ww_hornet_zm" ) )
                self.wa_ambient = "ww_hornet_ambient";
            else if ( level.wa_scarab && self holds( "sat_ww_scarab_zm" ) )
                self.wa_ambient = "scarabww_ambient";
            else if ( level.wa_locust && self holds( "sat_ww_locust_zm" ) )
            {
                self.wa_show_star = 1;
                self jotunn_charge( 0 );
            }

            if ( isdefined( self.wa_ambient ) )
            {
                self.wa_ambient_state = "on" + self.wa_visual_tail;
                if ( self.wa_ambient == "ww_hornet_ambient" )
                    self.wa_ambient_state = "on";
                if ( self show( self.wa_ambient, self.wa_ambient_state ) )
                    used( self.wa_ambient );
            }
        }

        if ( isdefined( self.wa_ambient ) && self.wa_ambient == "fireflyww_ambient" )
            self gauntlet_display();
    }
}

// Clear player-bound effects before the outgoing viewmodel is detached.
function private gauntlet_switch()
{
    level endon( #"game_ended" );
    self endon( #"wa_restart" );
    self endon( #"disconnect" );
    while ( true )
    {
        self waittill( #"weapon_switch_started" );
        if ( !self holds( "sat_ww_firefly_zm" ) && !isdefined( self.wa_gl_charging ) && ( !isdefined( self.wa_ambient ) || self.wa_ambient != "fireflyww_ambient" ) )
            continue;

        self.wa_gl_switch = 1;
        self gauntlet_clear();
        self.wa_visual_gun = undefined;
        used( "gauntlet_switch_resets" );
        self utility::waittill_any_timeout( 1.5, "weapon_change", "weapon_switch_canceled", "death" );
        self.wa_gl_switch = undefined;
        if ( !self holds( "sat_ww_firefly_zm" ) )
            self gauntlet_clear();
        else
            self.wa_visual_gun = undefined;
    }
}

function private gauntlet_clear()
{
    if ( !level.wa_firefly )
        return;
    self gauntlet_end_charge();
    self show( "fireflyww_ball", "off" );
    self show( "fireflyww_ammo_counter", "0" );
    self show( "fireflyww_ambient", "off" );
    self.wa_ball = undefined;
    self.wa_counter = undefined;
    if ( isdefined( self.wa_ambient ) && self.wa_ambient == "fireflyww_ambient" )
        self.wa_ambient = undefined;
    if ( isdefined( self.wa_heal_lit ) )
    {
        self notify( #"wa_heal_glow" );
        self show( "lightray_fx", "off" );
        self.wa_heal_lit = undefined;
    }
}

function private gauntlet_end_charge()
{
    if ( level.wa_firefly && ( isdefined( self.wa_gl_charging ) || self utility::function_9f2c41c1dcc8c94( "fireflyww_charge", "start" ) ) )
    {
        self show( "fireflyww_charge", "end" );
        self.wa_gl_charging = undefined;
    }
}

function private clear_visuals()
{
    if ( level.wa_firefly && ( isdefined( self.wa_gl_charging ) || isdefined( self.wa_heal_lit ) || ( isdefined( self.wa_ambient ) && self.wa_ambient == "fireflyww_ambient" ) ) )
        self gauntlet_clear();
    if ( isdefined( self.wa_ambient ) )
    {
        self show( self.wa_ambient, "off" );
        if ( self.wa_ambient == "ww_ruby_ambient" )
            self show( "ww_ruby_replenish", "off" );
    }
    if ( isdefined( self.wa_show_star ) )
    {
        self show( "ww_locust_charge", "off" );
        self show( "ww_locust_fireball_charge", "off" );
        self.wa_show_star = undefined;
    }
    self.wa_ambient = undefined;
    self.wa_visual_gun = undefined;
}

function private gauntlet_display()
{
    self.wa_rounds = self getweaponammoclip( self.currentweapon );
    self.wa_low = 1;
    if ( self.wa_visual_tail == "_pap" )
        self.wa_low = 2;
    if ( self isshooting() && !self ismeleeing() )
        self.wa_next = "muzzle";
    else if ( istrue( self.aether_shroud_active ) || istrue( self.time_carrier ) )
        self.wa_next = "off";
    else if ( self.wa_rounds == weaponclipsize( self.currentweapon ) )
        self.wa_next = "full";
    else if ( self.wa_rounds > self.wa_low )
        self.wa_next = "medium";
    else
        self.wa_next = "low";

    self.wa_next = self.wa_next + self.wa_visual_tail;
    if ( !isdefined( self.wa_ball ) || self.wa_ball != self.wa_next )
    {
        self.wa_ball = self.wa_next;
        if ( self show( "fireflyww_ball", self.wa_ball ) )
            used( "gauntlet_ball" );
    }
    if ( !isdefined( self.wa_counter ) || self.wa_counter != self.wa_rounds )
    {
        self.wa_counter = self.wa_rounds;
        self show( "fireflyww_ammo_counter", self.wa_counter + "" );
    }
}

function private jotunn_windup()
{
    level endon( #"game_ended" );
    self endon( #"disconnect" );
    self endon( #"wa_restart" );
    while ( true )
    {
        self waittill( #"heavy_melee_in" );
        if ( level.wa_locust && self holds( "sat_ww_locust_zm" ) && isdefined( self.wa_js_charge ) && self.wa_js_charge > 40 )
        {
            self show( "ww_locust_fireball_charge", "on" );
            self utility::waittill_any_return( "melee_fired", "locust_ww_offhand_both_unequipped", "mantle_start", "death", "weapon_switch_started" );
            self show( "ww_locust_fireball_charge", "off" );
        }
    }
}

// ---------------------------------------------------------------- shared watchers

function private watch_fired()
{
    level endon( #"game_ended" );
    self endon( #"disconnect" );
    self endon( #"wa_restart" );

    while ( true )
    {
        self waittill( #"weapon_fired", weapon );
        self.wa_fired_alt = isdefined( weapon ) && istrue( weapon.isalternate );

        if ( level.wa_ruby && self holds( "sat_ww_ruby_zm" ) )
        {
            self ufo_launch();
        }
        else if ( level.wa_firefly && self holds( "sat_ww_firefly_zm" ) && self.wa_fired_alt )
        {
            self gauntlet_overload();
        }
        else if ( level.wa_mantis && self holds_sundergat() )
        {
            self sundergat_fired();
        }
    }
}

function private watch_missile()
{
    level endon( #"game_ended" );
    self endon( #"disconnect" );
    self endon( #"wa_restart" );

    while ( true )
    {
        self waittill( #"missile_fire", projectile, weapon, hand );
        self.wa_shot_hand = hand;
        self.wa_shot_alt = isdefined( weapon ) && istrue( weapon.isalternate );

        if ( !isdefined( projectile ) )
        {
            continue;
        }

        if ( isdefined( projectile.wa_seen ) )
        {
            // reported for both hands: it is not known which one shot it
            if ( isdefined( projectile.wa_hand ) && isdefined( self.wa_shot_hand ) && projectile.wa_hand != self.wa_shot_hand )
            {
                projectile.wa_hand = undefined;
            }

            continue;
        }

        projectile.wa_seen = 1;
        projectile.wa_hand = self.wa_shot_hand;

        if ( level.wa_firefly && self holds( "sat_ww_firefly_zm" ) )
        {
            self.wa_gl_shot = gettime();
            projectile.wa_pap = is_pap( self, self.currentweapon );
            projectile thread gauntlet_stuck( self );
            projectile thread gauntlet_pierce( self );
        }
        else if ( level.wa_scarab && self holds( "sat_ww_scarab_zm" ) )
        {
            self scarab_shot( projectile );
        }
        else if ( level.wa_hornet && self.wa_shot_alt && self holds( "sat_ww_hornet_zm" ) )
        {
            projectile thread hornet_direct( self );
        }
    }
}

// 0 and 1 = a charge starts, 2 = it ends. Sundergat: see its own section.
// Warden's Blight: 0 and 1 = a bow is being drawn, 2 = one was let go. The
// upgraded one is a pair: each trigger is timed on its own, as in the game.
function private watch_charge()
{
    level endon( #"game_ended" );
    self endon( #"disconnect" );
    self endon( #"wa_restart" );
    self scarab_clear();
    self sundergat_stop( "off" );

    while ( true )
    {
        self waittill( #"hash_69562b0de38a064f", state );
        self.wa_state = state;

        if ( level.wa_firefly && self holds( "sat_ww_firefly_zm" ) )
        {
            if ( self.wa_state == 1 && !isdefined( self.wa_gl_switch ) )
            {
                self.wa_gl_charging = 1;
                if ( self show( "fireflyww_charge", "start" ) )
                    used( "gauntlet_native_charge" );
            }
            else if ( self.wa_state == 2 )
                self gauntlet_end_charge();
            continue;
        }

        if ( level.wa_mantis && self holds_sundergat() )
        {
            if ( self.wa_state == 2 )
            {
                self.wa_sg_end = gettime();
                self sundergat_stop( "end" );
            }
            else if ( self.wa_state == 0 || self.wa_state == 1 )
            {
                self sundergat_charge();
            }

            continue;
        }

        if ( !level.wa_scarab || !self holds( "sat_ww_scarab_zm" ) || self reloadbuttonpressed() )
        {
            self scarab_clear();
            continue;
        }

        self.wa_sc_pair = weapon::isakimbo( self.currentweapon );

        if ( self.wa_state == 2 )
        {
            self scarab_release();
        }
        else
        {
            self scarab_draw();
        }
    }
}

function private watch_melee()
{
    level endon( #"game_ended" );
    self endon( #"disconnect" );
    self endon( #"wa_restart" );

    while ( true )
    {
        self waittill( #"melee_fired" );

        if ( level.wa_scarab && self holds( "sat_ww_scarab_zm" ) )
        {
            self.wa_m_weapon = self.currentweapon;
            wait 0.12;
            self melee_hit( 50, 0 );
        }
        else if ( level.wa_hornet && self holds( "sat_ww_hornet_zm" ) )
        {
            // three extra claw swipes after the first
            self.wa_m_weapon = self.currentweapon;
            self.wa_m_swipes = 0;

            while ( self.wa_m_swipes < 3 )
            {
                wait 0.1;
                self melee_hit( 78, 0 );
                self.wa_m_swipes++;
            }
        }
        else if ( level.wa_locust && self holds( "sat_ww_locust_zm" ) )
        {
            // the swing itself hits one enemy; it cleaves up to two more
            self.wa_m_weapon = self.currentweapon;
            wait 0.1;
            self melee_hit( 128, 1 );
        }
    }
}

// cleave 0: the enemy nearest the crosshair takes the weapon's melee damage.
// cleave 1: that one was hit by the game already, so the next two take 1750.
function private melee_hit( reach, cleave )
{
    if ( !isalive( self ) || !isdefined( self.wa_m_weapon ) )
    {
        return;
    }

    self.wa_m_eye = self geteye();
    self.wa_m_dir = anglestoforward( self getplayerangles() );
    self.wa_m_list = getaiarrayinradius( self.origin, reach + 32 );
    self.wa_m_a = undefined;
    self.wa_m_b = undefined;
    self.wa_m_c = undefined;
    self.wa_m_da = 0.5;
    self.wa_m_db = 0.5;
    self.wa_m_dc = 0.5;
    self.wa_m_i = 0;

    while ( isdefined( self.wa_m_list ) && self.wa_m_i < self.wa_m_list.size )
    {
        self.wa_m_ai = self.wa_m_list[ self.wa_m_i ];
        self.wa_m_i++;

        if ( !can_hurt( self.wa_m_ai, self ) || distance( self.wa_m_eye, self.wa_m_ai chest() ) > reach )
        {
            continue;
        }

        self.wa_m_dot = vectordot( self.wa_m_dir, vectornormalize( self.wa_m_ai chest() - self.wa_m_eye ) );

        if ( self.wa_m_dot > self.wa_m_da )
        {
            self.wa_m_c = self.wa_m_b;
            self.wa_m_dc = self.wa_m_db;
            self.wa_m_b = self.wa_m_a;
            self.wa_m_db = self.wa_m_da;
            self.wa_m_a = self.wa_m_ai;
            self.wa_m_da = self.wa_m_dot;
        }
        else if ( self.wa_m_dot > self.wa_m_db )
        {
            self.wa_m_c = self.wa_m_b;
            self.wa_m_dc = self.wa_m_db;
            self.wa_m_b = self.wa_m_ai;
            self.wa_m_db = self.wa_m_dot;
        }
        else if ( self.wa_m_dot > self.wa_m_dc )
        {
            self.wa_m_c = self.wa_m_ai;
            self.wa_m_dc = self.wa_m_dot;
        }
    }

    if ( cleave )
    {
        self melee_damage( self.wa_m_b, 1750 );
        self melee_damage( self.wa_m_c, 1750 );
        return;
    }

    self melee_damage( self.wa_m_a, self.wa_m_weapon function_a7bd968152df51af() );
}

function private melee_damage( ai, amount )
{
    if ( isdefined( ai ) && isalive( ai ) && isdefined( amount ) )
    {
        ai dodamage( amount, ai chest(), self, self, "MOD_MELEE", self.wa_m_weapon, "torso_upper", undefined, 1 );
    }
}

// ---------------------------------------------------------------- LGM-1
// Each shot sends out a UFO that homes in on an enemy within 1500 units and
// 30 degrees, then deals 500 to everything within 64 units twice a second for
// 6.5 seconds. The round comes back to the clip when the UFO does.
// As in the real one, a shot is three small saucers that leave the barrel, circle
// the enemy with red beams on it, then fly back to the gun. The real saucer model
// only exists on Astra Malorum, so each one is a flat disc with a silver dome.
// self.ent = the point they circle, self.saucers = their carriers.

function private ufo_launch()
{
    if ( isdefined( self.wa_ufo_time ) && self.wa_ufo_time == gettime() )
    {
        return;
    }

    self.wa_ufo_time = gettime();
    self.wa_ufo = spawnstruct();
    self.wa_ufo.owner = self;
    self.wa_ufo.weapon = self.currentweapon;
    self.wa_ufo.eye = self geteye();
    self.wa_ufo.dir = anglestoforward( self getplayerangles() );
    self.wa_ufo.angles = self getplayerangles();
    self.wa_ufo.start = self getvieworigin() + rotatevector( ( 50, -2, -3 ), self.wa_ufo.angles );
    self.wa_ufo.from = self.origin;
    self.wa_lgm_out++;
    self.wa_lgm_idle = 0;
    self.wa_ufo thread ufo_fly();
    used( "lgm1_shots" );
}

function private ufo_fly()
{
    level endon( #"game_ended" );
    self.pap = is_pap( self.owner, self.weapon );
    self.ent = spawn( "script_model", self.start );

    if ( isdefined( self.ent ) )
    {
        self.ent.angles = ( 0, self.angles[ 1 ], 0 );
        self.ent setmodel( "tag_origin" );
        self.ent thread fx_follow( "wa_ufo_glow" );
        self ufo_saucers();
        self ufo_target( 1500, 0.866 );
        self ufo_travel();

        if ( self.reached )
        {
            self ufo_attack();
        }

        self ufo_beams_off();
        self ufo_home();
    }

    self ufo_clean();

    if ( isdefined( self.owner ) && self.owner holds( "sat_ww_ruby_zm" ) )
    {
        self.landing = "on";
        if ( is_pap( self.owner, self.owner.currentweapon ) )
            self.landing = "on_pap";
        if ( self.owner utility::function_7c10ea82c1e305b8( "ww_ruby_replenish", self.landing ) )
            used( "lgm1_replenish" );
    }

    // reload once the saucers are back
    wait 1.75;

    if ( isdefined( self.owner ) && isalive( self.owner ) )
    {
        self ufo_refill();
        self.owner.wa_lgm_out = max( self.owner.wa_lgm_out - 1, 0 );
    }
}

// Rounds return with the saucers. The real gun has no reserve; this one gets ten
// magazines of it when first held or Pack-a-Punched. If the magazine is empty with
// nothing left in the air, it fills up again.
function private watch_lgm_ammo()
{
    level endon( #"game_ended" );
    self endon( #"disconnect" );
    self endon( #"wa_restart" );
    self.wa_lgm_out = 0;
    self.wa_lgm_idle = 0;
    self.wa_lgm_gun = undefined;

    while ( true )
    {
        wait 0.5;

        if ( !level.wa_ruby || !self holds( "sat_ww_ruby_zm" ) )
        {
            continue;
        }

        if ( !isdefined( self.wa_lgm_gun ) || self.wa_lgm_gun != self.currentweapon )
        {
            self.wa_lgm_gun = self.currentweapon;
            self setweaponammoclip( self.wa_lgm_gun, weaponclipsize( self.wa_lgm_gun ) );
            self setweaponammostock( self.wa_lgm_gun, weaponclipsize( self.wa_lgm_gun ) * 10 );
            note( "lgm1_reserve_wanted", weaponclipsize( self.wa_lgm_gun ) * 10 );
            note( "lgm1_reserve_got", self getweaponammostock( self.wa_lgm_gun ) );
            continue;
        }

        if ( self getweaponammoclip( self.wa_lgm_gun ) > 0 )
        {
            self.wa_lgm_idle = 0;
            continue;
        }

        self.wa_lgm_idle++;

        // 12 s covers the longest flight, in case a squadron was lost
        if ( ( self.wa_lgm_out < 1 && self.wa_lgm_idle > 4 ) || self.wa_lgm_idle > 24 )
        {
            self.wa_lgm_out = 0;
            self.wa_lgm_idle = 0;
            self setweaponammoclip( self.wa_lgm_gun, weaponclipsize( self.wa_lgm_gun ) );
            used( "lgm1_safety_refills" );
        }
    }
}

function private ufo_saucers()
{
    ufo_sizes();
    self.saucers = [];
    self.parts = [];
    self.i = 0;

    while ( self.i < 3 )
    {
        self.one = spawn( "script_model", self.start );

        if ( isdefined( self.one ) )
        {
            self.one.angles = self.ent.angles;
            self.one setmodel( "tag_origin" );
            self.saucers[ self.saucers.size ] = self.one;
            self ufo_part( "eqp_sat_wm_landmine", level.wa_ufo_disc, ( 0, 0, 0 ) );
            self ufo_part( "offhand_t10_wm_zmb_bubblegum_wht_mary_paris", level.wa_ufo_dome, ( 0, 0, level.wa_ufo_top ) );
            self.one thread fx_follow( "wa_ufo_engine" );
        }

        self.i++;
    }

    // out of the barrel, opening into formation just in front of it
    waitframe();
    self.far = self.start + self.dir * 60;
    self.hit = trace::ray_trace( self.start, self.far, self.owner );

    if ( isdefined( self.hit ) && isdefined( self.hit[ "fraction" ] ) && self.hit[ "fraction" ] < 1 )
    {
        self.far = self.start;
    }

    if ( isdefined( self.ent ) )
    {
        self.ent.origin = self.far;
    }

    self.i = 0;

    while ( self.i < self.saucers.size && isdefined( self.ent ) )
    {
        if ( isdefined( self.saucers[ self.i ] ) )
        {
            self.saucers[ self.i ] moveto( self.far + rotatevector( ufo_offset( self.i, 14, 5 ), self.ent.angles ), 0.15 );
        }

        self.i++;
    }

    wait 0.15;
    self.i = 0;

    while ( self.i < self.saucers.size && isdefined( self.ent ) )
    {
        if ( isdefined( self.saucers[ self.i ] ) )
        {
            self.saucers[ self.i ] linkto( self.ent, "tag_origin", ufo_offset( self.i, 14, 5 ), ( 0, 0, 0 ) );
        }

        self.i++;
    }
}

// One visible piece of the saucer self.one.
function private ufo_part( model, scale, offset )
{
    self.part = spawn( "script_model", self.one.origin + offset );

    if ( isdefined( self.part ) )
    {
        self.part setmodel( model );

        if ( scale > 1 )
        {
            self.part setscale( scale );
        }

        self.part linkto( self.one, "tag_origin", offset, ( 0, 0, 0 ) );
        self.parts[ self.parts.size ] = self.part;
    }
}

// The game ignores scales below 1 (a 30-unit dome stayed 30 units), so both models
// are small ones that are only ever enlarged.
function private ufo_sizes()
{
    if ( !isdefined( level.wa_ufo_disc_r ) )
    {
        level.wa_ufo_disc_r = model_radius( "eqp_sat_wm_landmine", 5 );
        level.wa_ufo_dome_r = model_radius( "offhand_t10_wm_zmb_bubblegum_wht_mary_paris", 1 );
        note( "ufo_disc_radius", level.wa_ufo_disc_r );
        note( "ufo_dome_radius", level.wa_ufo_dome_r );
    }

    level.wa_ufo_disc = max( getdvarfloat( @"wa_ufo_scale", 1 ), 1 );
    level.wa_ufo_size = level.wa_ufo_disc_r * level.wa_ufo_disc;
    level.wa_ufo_dome = max( level.wa_ufo_size * 0.4 / level.wa_ufo_dome_r, 1 );
    level.wa_ufo_top = level.wa_ufo_size * 0.2;
}

function private model_radius( model, fallback )
{
    level.wa_mr = getxmodelboundshalfsize( model );

    if ( isdefined( level.wa_mr ) && max( level.wa_mr[ 0 ], level.wa_mr[ 1 ] ) > 0.1 )
    {
        return max( level.wa_mr[ 0 ], level.wa_mr[ 1 ] );
    }

    return fallback;
}

// Place of saucer number n on a ring of radius r, the odd one higher by up.
function private ufo_offset( n, r, up )
{
    return ( cos( n * 120 ) * r, sin( n * 120 ) * r, ( n % 2 ) * up );
}

// Saucers leave the tight formation and spread out around the enemy.
function private ufo_spread()
{
    self.ring = 55;

    if ( isdefined( self.target.aicategory ) && self.target.aicategory == "boss" )
    {
        self.ring = 130;
    }
    else if ( isdefined( self.target.aicategory ) && self.target.aicategory != "normal" )
    {
        self.ring = 80;
    }

    self.i = 0;

    while ( self.i < self.saucers.size )
    {
        if ( isdefined( self.saucers[ self.i ] ) )
        {
            self.saucers[ self.i ] unlink();
            self.saucers[ self.i ] moveto( self.ent.origin + rotatevector( ufo_offset( self.i, self.ring, 24 ), self.ent.angles ), 0.15 );
        }

        self.i++;
    }

    wait 0.15;
    self.beams = [];
    self.i = 0;

    while ( self.i < self.saucers.size && isdefined( self.ent ) )
    {
        if ( isdefined( self.saucers[ self.i ] ) )
        {
            if ( isdefined( level._effect[ "wa_ufo_beam" ] ) )
            {
                self.beams[ self.beams.size ] = playfxontagsbetweenclients( level._effect[ "wa_ufo_beam" ], self.saucers[ self.i ], "tag_origin", self.ent, "tag_origin" );
            }
        }

        self.i++;
    }

    if ( isdefined( self.ent ) )
    {
        self.ent thread fx_follow( "wa_ufo_hit" );
    }
}

function private ufo_beams_off()
{
    self.i = 0;

    while ( isdefined( self.beams ) && self.i < self.beams.size )
    {
        if ( isdefined( self.beams[ self.i ] ) )
        {
            self.beams[ self.i ] delete();
        }

        self.i++;
    }
}

// 0.25 s flight back to the gun, as in the real one
function private ufo_home()
{
    if ( isdefined( self.owner ) && isalive( self.owner ) )
    {
        self.home = self.owner getvieworigin() + rotatevector( ( 0, 0, -2 ), self.owner getplayerangles() );
        if ( self.owner getcamerathirdperson() && self.owner tagexists( "tag_flash" ) )
            self.home = self.owner gettagorigin( "tag_flash" );
        self.i = 0;

        while ( self.i < self.saucers.size )
        {
            if ( isdefined( self.saucers[ self.i ] ) )
            {
                if ( self.saucers[ self.i ] islinked() )
                    self.saucers[ self.i ] unlink();
                self.saucers[ self.i ] thread fx_follow( "wa_ufo_return" );
                self.saucers[ self.i ] rotateto( ( 0, self.angles[ 1 ] + 180, 0 ), 0.15 );
                self.saucers[ self.i ] moveto( self.ent.origin + ufo_offset( self.i, 10, 4 ), 0.1 );
            }

            self.i++;
        }
    }

    wait 0.1;
    if ( isdefined( self.home ) )
    {
        self.i = 0;
        while ( self.i < self.saucers.size )
        {
            if ( isdefined( self.saucers[ self.i ] ) )
                self.saucers[ self.i ] moveto( self.home, 0.15, 0.05, 0 );
            self.i++;
        }
    }
    wait 0.15;
}

function private ufo_clean()
{
    self.i = 0;

    while ( isdefined( self.parts ) && self.i < self.parts.size )
    {
        if ( isdefined( self.parts[ self.i ] ) )
        {
            self.parts[ self.i ] delete();
        }

        self.i++;
    }

    self.i = 0;

    while ( isdefined( self.saucers ) && self.i < self.saucers.size )
    {
        if ( isdefined( self.saucers[ self.i ] ) )
        {
            self.saucers[ self.i ] delete();
        }

        self.i++;
    }

    if ( isdefined( self.ent ) )
    {
        self.ent delete();
    }
}

function private ufo_refill()
{
    // Pack-a-Punched while the UFO was out: refill the new version instead
    if ( !self.owner hasweapon( self.weapon ) )
    {
        if ( !self.owner holds( "sat_ww_ruby_zm" ) )
        {
            return;
        }

        self.weapon = self.owner.currentweapon;
    }

    self.clip = self.owner getweaponammoclip( self.weapon ) + 1;

    if ( self.clip <= weaponclipsize( self.weapon ) )
    {
        self.owner setweaponammoclip( self.weapon, self.clip );
    }
    else if ( self.owner getweaponammostock( self.weapon ) < weaponclipsize( self.weapon ) * 10 )
    {
        // reloaded from the reserve meanwhile: the round goes back there
        self.owner setweaponammostock( self.weapon, self.owner getweaponammostock( self.weapon ) + 1 );
    }
}

function private ufo_target( range, min_dot )
{
    self.target = undefined;
    self.best = range;
    self.flat = vectornormalize( ( self.dir[ 0 ], self.dir[ 1 ], 0 ) );
    self.list = getaiarrayinradius( self.from, range );
    self.i = 0;

    while ( isdefined( self.list ) && self.i < self.list.size )
    {
        self.ai = self.list[ self.i ];
        self.i++;

        if ( !can_hurt( self.ai, self.owner ) || istrue( self.ai.ignore_ufogun ) )
        {
            continue;
        }

        self.to = self.ai.origin - self.eye;
        self.dist = distance( self.from, self.ai.origin );

        if ( self.dist >= self.best )
        {
            continue;
        }

        // anything closer than 64 units counts in a much wider cone
        if ( vectordot( self.flat, vectornormalize( ( self.to[ 0 ], self.to[ 1 ], 0 ) ) ) < min_dot && self.dist > 64 )
        {
            continue;
        }

        if ( !utility::can_trace_to_ai( self.eye, self.ai ) )
        {
            continue;
        }

        self.best = self.dist;
        self.target = self.ai;
    }
}

function private ufo_travel()
{
    self.reached = 0;
    self.flown = 0;
    self.homing = isdefined( self.target );

    while ( self.flown < 2000 && isdefined( self.ent ) && isdefined( self.owner ) )
    {
        if ( self.homing )
        {
            if ( !can_hurt( self.target, self.owner ) )
            {
                return;
            }

            self.goal = self.target chest();
            self.step = distance( self.ent.origin, self.goal );

            if ( self.step <= 50 )
            {
                self.reached = 1;
                return;
            }

            self.next = self.ent.origin + vectornormalize( self.goal - self.ent.origin ) * 50;
        }
        else
        {
            self.next = self.ent.origin + self.dir * 50;
            self.hit = trace::ray_trace( self.ent.origin, self.next, self.owner );

            if ( isdefined( self.hit ) && isdefined( self.hit[ "fraction" ] ) && self.hit[ "fraction" ] < 1 )
            {
                return;
            }
        }

        self.ent moveto( self.next, 0.05 );
        self.flown += 50;
        wait 0.05;
    }
}

function private ufo_attack()
{
    self.centre = self.target chest();
    self ufo_spread();
    self.turn = self.ent.angles[ 1 ];
    self.tick = 0;
    self.gone = 0;

    // 6.5 s of attack, a hit every 0.5 s
    while ( self.tick < 130 && isdefined( self.owner ) && isdefined( self.ent ) )
    {
        if ( !self.gone && self.tick % 10 == 0 && isdefined( self.target ) )
        {
            self.hits = hurt_radius( self.owner, self.target.origin, 64, 500, "MOD_RIFLE_BULLET", self.weapon );
        }

        if ( !self.gone && ( !isdefined( self.target ) || !can_hurt( self.target, self.owner ) ) )
        {
            self.gone = 1;
        }

        if ( !self.gone )
        {
            self.centre = self.target chest();
        }
        else if ( self.tick >= 24 )
        {
            // a weak enemy dies to the first hit: finish one lap where it stood
            return;
        }

        self ufo_orbit();
        self.tick++;
        wait 0.05;
    }
}

// One step of the flight round the enemy: every saucer is moved along its own
// circle, 300 degrees a second, bobbing up and down on the way.
function private ufo_orbit()
{
    self.turn += 15;
    self.ent moveto( self.centre, 0.05 );
    self.i = 0;

    while ( self.i < self.saucers.size )
    {
        if ( isdefined( self.saucers[ self.i ] ) )
        {
            self.at = self.turn + self.i * 120;
            // Bank through the turn and dive toward the target in sequence.
            self.phase = self.at * 2 + self.tick * 3;
            self.radius = self.ring * ( 1 - 0.16 * sin( self.phase ) );
            self.height = 10 + 19 * cos( self.phase );
            self.saucers[ self.i ] rotateto( ( 8 * sin( self.phase ), self.at + 90, -18 - 9 * cos( self.phase ) ), 0.05 );
            self.saucers[ self.i ] moveto( self.centre + ( cos( self.at ) * self.radius, sin( self.at ) * self.radius, self.height ), 0.05 );
        }

        self.i++;
    }

    if ( self.tick == 20 )
    {
        used( "lgm1_laps" );

        if ( isdefined( self.saucers[ 0 ] ) )
        {
            // where saucer 0 really is, seen from the enemy: shows whether it flies
            note( "lgm1_lap_distance", distance( self.saucers[ 0 ].origin, self.centre ) );
        }
    }
}

// ---------------------------------------------------------------- Sundergat
// Holding fire: the player carries the real charge glow and heartbeat on every
// map, but only the home map's script switches them on. Charged for 2 seconds:
// 5000 to everything in front within 200 units. Let go on the heartbeat: also
// 10000 along the aim, out to 1000 units. Costs 2 rounds from the reserve.
// The real blast and beam pictures ship only with the home map, so a similar
// blast and a blue beam stand in for them.

// Reads level.wa_gun, set by the caller: weapons are only safe in fields.
function private is_sundergat()
{
    return isdefined( level.wa_gun ) && isdefined( level.wa_gun.basename ) && level.wa_gun.basename == "sat_ww_mantis_zm" && isdefined( level.wa_gun.attachments ) && arraycontains( level.wa_gun.attachments, "sat_bar_ww_mantis" );
}

function private holds_sundergat()
{
    level.wa_gun = self.currentweapon;
    return isalive( self ) && is_sundergat();
}

function private on_weapon( params )
{
    if ( !isdefined( level.wa_mantis ) || !level.wa_mantis || !isdefined( self.wa_sg_on ) || !isdefined( params ) )
    {
        return;
    }

    level.wa_gun = params.weapon;

    if ( is_sundergat() )
    {
        return;
    }

    self.wa_sg_start = undefined;
    self sundergat_stop( "off" );
}

// self = the zombie; must give back the damage.
function private sundergat_hit( params )
{
    level.wa_gun = params.objweapon;

    if ( isplayer( params.eattacker ) && is_sundergat() && ( !isdefined( params.smeansofdeath ) || params.smeansofdeath != "MOD_MELEE" ) )
    {
        self.b_disable_annihilate = 1;
        self show( "ww_mantis2_soul_impact", "on" );
        used( "sundergat_hits" );

        if ( istrue( self.wa_shown ) )
        {
            used( "sundergat_hit_effect_shown" );
        }

        if ( params.idamage >= self.health )
        {
            self utility::ent_flag_set( "dissolve" );
        }
    }

    return params.idamage;
}

// The real gun knocks a glowing soul out of what it kills, the way the shot went.
// That object ships only with Paradox Junction, so the ghost body of Aether Shroud's
// shadow clone, which is loaded on every map, is thrown out instead. At most 6 at
// once; a charged shot can kill a whole crowd.
function private sundergat_soul( vdir, owner )
{
    if ( !isdefined( level.wa_souls ) )
    {
        level.wa_souls = 0;
    }

    if ( level.wa_souls >= 6 || !isdefined( vdir ) || !isdefined( owner.operatorcustomization ) || !isdefined( owner.operatorcustomization.skinref ) )
    {
        return;
    }

    level.wa_souls++;
    level.wa_so = spawnstruct();
    level.wa_so.pos = self.origin;
    level.wa_so.dir = vectornormalize( ( vdir[ 0 ], vdir[ 1 ], 0 ) );
    level.wa_so.skin = owner.operatorcustomization.skinref;
    level.wa_so thread sundergat_soul_run();
    used( "sundergat_souls" );
}

function private sundergat_soul_run()
{
    self.ent = spawn( "script_model", self.pos );

    if ( isdefined( self.ent ) )
    {
        // facing back at the shooter, as in the real one
        self.ent.angles = vectortoangles( self.dir * -1 );

        // the same calls as the afterimage in aether_shroud_augments.gsc:
        // function_ce21f4102d5d17f6 = wear an operator skin with this ghost look
        self.ent function_ce21f4102d5d17f6( self.skin, "super_combat_hologram_aether_shadow_clone" );
        self.ent scriptmodelplayanim( "mp_stand_melee_hit_01_me_fists" );
        self.lit = self.ent show( "fx", "on" );
        note( "sundergat_soul_ghost", self.lit );
        // Break free at impact, then rise as the backwards impulse dies away.
        self.yaw = self.ent.angles[ 1 ];
        self.lean = randomfloatrange( -12, 12 );
        self.ent rotateto( ( -25, self.yaw, self.lean ), 0.2 );
        self.ent moveto( self.pos + self.dir * 44 + ( 0, 0, 9 ), 0.2, 0, 0.1 );
        wait 0.2;
        if ( isdefined( self.ent ) )
        {
            self.ent rotateto( ( -8, self.yaw + self.lean, 0 ), 0.65, 0, 0.35 );
            self.ent moveto( self.pos + self.dir * 98 + ( 0, 0, 36 ), 0.65, 0, 0.35 );
            wait 0.65;
        }
        if ( isdefined( self.ent ) )
        {
            self.ent moveto( self.pos + self.dir * 110 + ( 0, 0, 73 ), 0.7, 0.1, 0.35 );
            wait 0.6;
            if ( isdefined( self.ent ) )
                self.ent show( "fx", "off" );
            wait 0.1;
        }
    }

    if ( isdefined( self.ent ) )
    {
        self.ent delete();
    }

    level.wa_souls--;
}

function private sundergat_charge()
{
    if ( self isshooting() )
    {
        return;
    }

    self notify( #"wa_sg_stop" );
    self.wa_sg_on = 1;
    self.wa_sg_start = gettime();
    self.wa_sg_end = undefined;
    self.wa_sg_tail = "";

    self.wa_sg_pap = 0;

    if ( utility::issharedfuncdefined( #"zombie", #"get_pap_level" ) )
    {
        self.wa_sg_pap = self utility::callsharedfunc( #"zombie", #"get_pap_level", self.currentweapon );
    }

    if ( isdefined( self.wa_sg_pap ) && self.wa_sg_pap > 0 )
    {
        self.wa_sg_tail = "_pap";
    }

    val::set( "wa_sundergat", "mantle", 0 );
    val::set( "wa_sundergat", "sprint", 0 );
    val::set( "wa_sundergat", "offhand_weapons", 0 );
    val::set( "wa_sundergat", "gesture", 0 );
    val::set( "wa_sundergat", "allow_haywire", 0 );
    val::set( "wa_sundergat", "melee", 0 );
    self show( "ww_mantis_charge", "start" + self.wa_sg_tail );
    note( "sundergat_glow_shown", istrue( self.wa_shown ) );
    used( "sundergat_charges" );
    self thread sundergat_heartbeat();
}

function private sundergat_heartbeat()
{
    level endon( #"game_ended" );
    self endon( #"death" );
    self endon( #"disconnect" );
    self endon( #"wa_restart" );
    self endon( #"wa_sg_stop" );
    wait 2;

    while ( true )
    {
        self show( "ww_mantis_heartbeat", "beat" + self.wa_sg_tail );
        wait 0.5;
        self show( "ww_mantis_heartbeat", "base" );
        wait 1.5;
    }
}

// how = "end" (let go) or "off" (gun put away)
function private sundergat_stop( how )
{
    if ( !isdefined( self.wa_sg_on ) )
    {
        return;
    }

    self notify( #"wa_sg_stop" );
    self.wa_sg_on = undefined;
    val::reset_all( "wa_sundergat" );
    self show( "ww_mantis_heartbeat", "off" );
    self show( "ww_mantis_charge", how );
}

// The shot and the end of the charge are reported together, in either order.
function private sundergat_fired()
{
    if ( !isdefined( self.wa_sg_start ) )
    {
        return;
    }

    self.wa_sg_ms = gettime() - self.wa_sg_start;

    if ( isdefined( self.wa_sg_end ) )
    {
        self.wa_sg_ms = self.wa_sg_end - self.wa_sg_start;

        if ( gettime() - self.wa_sg_end > 150 )
        {
            self.wa_sg_start = undefined;
            return;
        }
    }

    self.wa_sg_start = undefined;

    if ( self.wa_sg_ms < 2000 || self getweaponammostock( self.currentweapon ) < 2 )
    {
        return;
    }

    self setweaponammostock( self.currentweapon, self getweaponammostock( self.currentweapon ) - 2 );
    self.wa_sg = spawnstruct();
    self.wa_sg.owner = self;
    self.wa_sg.weapon = self.currentweapon;
    self.wa_sg.eye = self geteye();
    self.wa_sg.from = self.origin;
    self.wa_sg.dir = anglestoforward( self getplayerangles() );
    self.wa_sg.beam = ( self.wa_sg_ms - 2000 ) % 2000 < 500;
    used( "sundergat_charged_shots" );

    if ( self.wa_sg.beam )
    {
        used( "sundergat_heartbeat_shots" );
    }

    self.wa_sg thread sundergat_purge();
}

function private sundergat_purge()
{
    level endon( #"game_ended" );
    self thread purge_wave();
    self.list = getaiarrayinradius( self.from, 200 );
    self.i = 0;

    while ( isdefined( self.list ) && self.i < self.list.size )
    {
        self.ai = self.list[ self.i ];
        self.i++;

        if ( can_hurt( self.ai, self.owner ) && vectordot( self.dir, vectornormalize( self.ai chest() - self.eye ) ) >= 0.5 )
        {
            self.ai knock_down( self.ai.origin );
        }
    }

    if ( self.beam )
    {
        self.near = self.eye + self.dir * 200;
        self.far = self.eye + self.dir * 1000;
        self.hit = trace::ray_trace( self.eye, self.far, self.owner, trace::create_contents( 0, 1, 0, 1, 1, 1 ) );

        if ( isdefined( self.hit ) && isdefined( self.hit[ "position" ] ) )
        {
            self.far = self.hit[ "position" ];
        }

        self thread soul_beam();

        if ( distance( self.eye, self.far ) > 200 )
        {
            hurt_line( self.owner, self.near, self.far, 32, 10000, "MOD_IMPACT", self.weapon, 50 );
        }
    }

    self.i = 0;
    self.n = 0;

    while ( isdefined( self.list ) && self.i < self.list.size && isdefined( self.owner ) )
    {
        self.ai = self.list[ self.i ];
        self.i++;

        if ( !can_hurt( self.ai, self.owner ) || vectordot( self.dir, vectornormalize( self.ai chest() - self.eye ) ) < 0.5 )
        {
            continue;
        }

        self.ai.b_disable_annihilate = 1;
        self.ai show( "ww_mantis2_soul_impact", "on" );
        self.ai dodamage( 5000, self.from, self.owner, self.owner, "MOD_IMPACT", self.weapon );
        self.n++;

        if ( self.n % 6 == 0 )
        {
            waitframe();
        }
    }
}

// The blue beam of a shot let go on the heartbeat.
function private purge_wave()
{
    level endon( #"game_ended" );
    self.wave_start = self.eye - ( 0, 0, 14 );
    self.wave_end = self.wave_start + self.dir * 185;
    self.wave_trace = trace::ray_trace( self.wave_start, self.wave_end, self.owner, trace::create_contents( 0, 1, 0, 1, 1, 1 ) );
    if ( isdefined( self.wave_trace ) && isdefined( self.wave_trace[ "position" ] ) )
        self.wave_end = self.wave_trace[ "position" ];
    self.wave = spawn( "script_model", self.wave_start + ( self.wave_end - self.wave_start ) * 0.2 );
    if ( !isdefined( self.wave ) )
        return;
    self.wave setmodel( "tag_origin" );
    self.wave.angles = vectortoangles( self.dir );
    self.wave thread fx_follow( "wa_purge" );
    wait 0.05;
    self.wave moveto( self.wave_end, 0.2, 0, 0.1 );
    wait 0.45;
    if ( isdefined( self.wave ) )
        self.wave delete();
}

// The heartbeat bolt travels out to the traced hit and collapses from the muzzle.
function private soul_beam()
{
    level endon( #"game_ended" );
    self.near_ent = spawn( "script_model", self.eye + self.dir * 40 - ( 0, 0, 8 ) );
    self.far_ent = spawn( "script_model", self.eye + self.dir * 48 );

    if ( isdefined( self.near_ent ) && isdefined( self.far_ent ) && isdefined( level._effect[ "wa_soul_beam" ] ) )
    {
        self.near_ent setmodel( "tag_origin" );
        self.far_ent setmodel( "tag_origin" );
        waitframe();
        self.beam_fx = playfxontagsbetweenclients( level._effect[ "wa_soul_beam" ], self.near_ent, "tag_origin", self.far_ent, "tag_origin" );
        self.far_ent moveto( self.far, 0.1 );
        wait 0.1;
        fx_at( "wa_soul", self.far );
        wait 0.1;
        self.near_ent moveto( self.far, 0.1 );
        wait 0.1;

        if ( isdefined( self.beam_fx ) )
        {
            self.beam_fx delete();
        }
    }

    if ( isdefined( self.near_ent ) )
    {
        self.near_ent delete();
    }

    if ( isdefined( self.far_ent ) )
    {
        self.far_ent delete();
    }
}

// The Sundergat of the loadout menu (lua\zm_wonder_anywhere_post.lua) is stored in
// the class as sat_dm_tasman, a rifle the menus keep hidden. Swap it for the real
// gun, built the way the game's workbench does it.
function private class_sundergat()
{
    level endon( #"game_ended" );
    self endon( #"death" );
    self endon( #"disconnect" );
    self endon( #"wa_restart" );
    self.wa_cs_i = 0;

    while ( !isdefined( self.var_c7bccb68d21bc6bb ) && self.wa_cs_i < 50 )
    {
        self.wa_cs_i++;
        wait 0.1;
    }

    self.wa_cs_class = self.var_c7bccb68d21bc6bb;

    if ( !isdefined( self.wa_cs_class ) )
    {
        return;
    }

    self.wa_cs_first = is_carrier( self.wa_cs_class.loadoutprimary );

    if ( !self.wa_cs_first && !is_carrier( self.wa_cs_class.loadoutsecondary ) && !is_carrier( self.wa_cs_class.loadouttertiary ) )
    {
        return;
    }

    self.wa_cs_new = weapon::buildweapon( "sat_ww_mantis_zm" );
    self.wa_cs_new = self.wa_cs_new withattachment( "sat_bar_ww_mantis" );
    self.wa_cs_new = self.wa_cs_new withoutattachment( "sat_rec_ww_mantis" );
    self.wa_cs_new = self.wa_cs_new withattachment( "sat_rec_ww_mantis2" );

    // load it first, or the game stops for seconds while it is given
    self loadweaponsforplayer( [ self.wa_cs_new ], 1 );
    self.wa_cs_i = 0;

    while ( !self hasloadedviewweapons( [ self.wa_cs_new ] ) && self.wa_cs_i < 100 )
    {
        self.wa_cs_i++;
        wait 0.1;
    }

    // the class gun can arrive a moment after the spawn
    wait 1;
    self.wa_cs_list = self getweaponslistprimaries();
    self.wa_cs_i = 0;
    self.wa_cs_old = undefined;

    while ( self.wa_cs_i < self.wa_cs_list.size )
    {
        if ( self.wa_cs_list[ self.wa_cs_i ].basename == "sat_dm_tasman_mp" )
        {
            self.wa_cs_old = self.wa_cs_list[ self.wa_cs_i ];
        }

        self.wa_cs_i++;
    }

    // respawned with other guns, or it is a gun from the box: leave it
    if ( !isdefined( self.wa_cs_old ) )
    {
        note( "class_sundergat", "class gun not held" );
        nengine_store_save( "wonder_anywhere", "state" );
        return;
    }

    self takeweapon( self.wa_cs_old );
    self giveweapon( self.wa_cs_new, undefined, 0, -1, 0 );
    self assignweaponprimaryslot( self.wa_cs_new );
    self setweaponammoclip( self.wa_cs_new, weaponclipsize( self.wa_cs_new ) );
    self setweaponammostock( self.wa_cs_new, weaponstartammo( self.wa_cs_new ) );
    self item_weapon::function_40e1cbd0e1f47d1a( self.wa_cs_new, 6 );

    if ( self.wa_cs_first )
    {
        self switchtoweaponimmediate( self.wa_cs_new );
    }

    note( "class_sundergat", "given " + self hasweapon( self.wa_cs_new ) );
    nengine_store_save( "wonder_anywhere", "state" );
}

function private is_carrier( ref )
{
    return isdefined( ref ) && isstring( ref ) && issubstr( ref, "sat_dm_tasman" );
}

// ---------------------------------------------------------------- Hornet weapon
// The thrown shot deals 6000 on a direct hit and leaves a cloud for 6 seconds:
// 1000 twice a second within 128 units.

function private hornet_direct( owner )
{
    self endon( #"death" );
    self.wa_owner = owner;
    self.wa_weapon = owner.currentweapon;

    self waittill( #"projectile_impact_ai", ai );

    if ( can_hurt( ai, self.wa_owner ) )
    {
        ai dodamage( 6000, ai chest(), self.wa_owner, self.wa_owner, "MOD_ELEMENTAL_TOXIC", self.wa_weapon, "torso_upper", undefined, 0 );
    }
}

function private watch_impact()
{
    level endon( #"game_ended" );
    self endon( #"disconnect" );
    self endon( #"wa_restart" );

    while ( true )
    {
        self waittill( #"projectile_impact", weapon, position );

        if ( !level.wa_hornet || !isdefined( position ) || !self holds( "sat_ww_hornet_zm" ) )
        {
            continue;
        }

        self.wa_cloud = spawnstruct();
        self.wa_cloud.owner = self;
        self.wa_cloud.weapon = self.currentweapon;
        self.wa_cloud.pos = position;
        self.wa_cloud thread hornet_cloud();
        used( "hornet_clouds" );
    }
}

function private hornet_cloud()
{
    level endon( #"game_ended" );
    self.hit = trace::ray_trace( self.pos, self.pos - ( 0, 0, 10000 ) );

    if ( isdefined( self.hit ) && isdefined( self.hit[ "position" ] ) && self.hit[ "fraction" ] < 0.99 )
    {
        self.pos = self.hit[ "position" ];
    }

    // like the real one: one flash, then a pool lying on the ground for 6 seconds
    self.pap = is_pap( self.owner, self.weapon );
    fx_timed( "wa_spirit_hit", self.pos + ( 0, 0, 8 ), 1.5 );

    if ( self.pap )
    {
        fx_at( "wa_frost_pap", self.pos + ( 0, 0, 8 ) );
    }

    self hornet_pool();
    self.tick = 0;

    while ( self.tick < 12 && isdefined( self.owner ) )
    {
        // only if no pool could be made: the small clouds, renewed every 2 s
        if ( self.pools == 0 && self.tick % 4 == 0 )
        {
            self hornet_cloud_fill( min( 3, 6 - self.tick * 0.5 ) );
        }

        self.hits = hurt_radius( self.owner, self.pos, 128, 1000, "MOD_ELEMENTAL_TOXIC", self.weapon );
        self.tick++;
        wait 0.5;
    }

    self hornet_pool_end();
}

// The real pool ships only with Kowakujo. These two ship with every map: a green
// toxic pool of the same 128 units, and frost for the blue Pack-a-Punched one.
// They only look; the damage comes from hornet_cloud.
function private hornet_pool()
{
    self.pools = 0;
    self.pool = [];
    self.off = "off_128";

    if ( self.pap )
    {
        self.off = "off";
        self hornet_pool_add( "scriptable_zombie_frost_aoe", self.pos, "on" );
        if ( self.pools > 0 )
            self thread hornet_ripple();
    }

    if ( self.pools == 0 )
    {
        self.off = "off_128";
        self hornet_pool_add( "scriptable_zombie_phobos_toxic_gas", self.pos, "on_128" );
    }

    if ( self.pools == 0 )
    {
        used( "hornet_pools_missing" );
    }
    else if ( self.off == "off" )
    {
        used( "hornet_pools_blue" );
    }
    else
    {
        used( "hornet_pools_green" );
    }
}

// Bloom outward after contact. Each patch is retired by hornet_pool_end.
function private hornet_ripple()
{
    level endon( #"game_ended" );
    self endon( #"wa_pool_done" );
    self.ripple = 0;
    self.bearing = randomfloatrange( 0, 120 );
    while ( self.ripple < 3 )
    {
        wait 0.05;
        self.edge = self.pos + ( cos( self.bearing ) * 60, sin( self.bearing ) * 60, 0 );
        self.surface = trace::ray_trace( self.edge + ( 0, 0, 24 ), self.edge - ( 0, 0, 24 ) );
        if ( isdefined( self.surface ) && isdefined( self.surface[ "position" ] ) && self.surface[ "fraction" ] < 1 )
            self hornet_pool_add( "scriptable_zombie_frost_aoe", self.surface[ "position" ], "on" );
        self.ripple++;
        self.bearing += 120;
    }
}

function private hornet_pool_add( name, pos, state )
{
    self.made = spawnscriptable( name, pos, ( 0, 0, 0 ) );

    if ( !isdefined( self.made ) )
    {
        return;
    }

    self.lit = self.made utility::function_7c10ea82c1e305b8( "base", state );

    if ( self.lit )
    {
        self.pool[ self.pools ] = self.made;
        self.pools++;
    }
    else
    {
        self.made freescriptable();
    }
}

function private hornet_pool_end()
{
    self notify( #"wa_pool_done" );
    self.i = 0;

    while ( self.i < self.pools )
    {
        if ( isdefined( self.pool[ self.i ] ) )
        {
            self.lit = self.pool[ self.i ] utility::function_7c10ea82c1e305b8( "base", self.off );
        }

        self.i++;
    }

    wait 1;
    self.i = 0;

    while ( self.i < self.pools )
    {
        if ( isdefined( self.pool[ self.i ] ) )
        {
            self.pool[ self.i ] freescriptable();
        }

        self.i++;
    }
}

// The effect is small, so seven of them cover the 128 units that hurt.
function private hornet_cloud_fill( secs )
{
    fx_timed( "wa_spirit", self.pos + ( 0, 0, 4 ), secs );
    self.i = 0;

    while ( self.i < 6 )
    {
        fx_timed( "wa_spirit", self.pos + ( cos( self.i * 60 ) * 75, sin( self.i * 60 ) * 75, 4 ), secs );
        self.i++;
    }
}

// One kill in five turns the zombie into a cat for 4-6 seconds, 10 cats at most,
// as in the real weapon. Its animated cat exists on its home map only; the
// beckoning cat figure takes its place. self = the zombie, body = its corpse.
function private hornet_cat( body )
{
    if ( !isdefined( level.wa_cats ) )
    {
        level.wa_cats = 0;
    }

    if ( level.wa_cats >= 10 || randomint( 100 ) >= 20 || !isdefined( self.aicategory ) || self.aicategory != "normal" )
    {
        return;
    }

    level.wa_cats++;
    level.wa_cat = spawnstruct();
    level.wa_cat.body = body;
    level.wa_cat.pos = self.origin;
    level.wa_cat.yaw = self.angles[ 1 ];
    level.wa_cat thread hornet_cat_run();
    used( "hornet_cats" );
}

function private hornet_cat_run()
{
    level endon( #"game_ended" );
    fx_timed( "wa_spirit_hit", self.pos + ( 0, 0, 40 ), 1.5 );
    wait 0.55;

    if ( isdefined( self.body ) )
    {
        self.body delete();
    }

    self.hit = trace::ray_trace( self.pos + ( 0, 0, 30 ), self.pos - ( 0, 0, 10000 ), self.body );

    if ( isdefined( self.hit ) && isdefined( self.hit[ "position" ] ) && self.hit[ "fraction" ] < 0.99 )
    {
        self.pos = self.hit[ "position" ];
    }

    self.cat = spawn( "script_model", self.pos + ( 0, 0, 34 ) );

    if ( isdefined( self.cat ) )
    {
        self.cat.angles = ( 0, self.yaw, 0 );
        self.cat setmodel( "sat_zm_automata_toy_beckoning_cat_equipment" );
        fx_timed( "wa_spirit_burst", self.pos + ( 0, 0, 8 ), 1.5 );
        self.until = gettime() + randomint( 2001 ) + 4000;
        self.cat moveto( self.pos, 0.25, 0.2, 0 );
        self.cat rotateto( ( 12, self.yaw, 0 ), 0.25 );
        wait 0.25;
        self.cat rotateto( ( -16, self.yaw, 0 ), 0.2 );
        self.cat moveto( self.pos + ( 0, 0, 4 ), 0.2, 0, 0.1 );
        wait 0.2;
        self.cat moveto( self.pos, 0.2 );
        self.cat rotateto( ( 0, self.yaw, 0 ), 0.2 );
        wait 0.25;
        // The original chooses zero, one or two circles before sitting.
        self.steps = randomint( 3 ) * 16;
        self.step = 0;
        self.side = ( sin( self.yaw ) * -1, cos( self.yaw ), 0 );
        while ( self.step < self.steps && isdefined( self.cat ) )
        {
            self.step++;
            self.heading = self.yaw + self.step * 22.5;
            self.foot = self.pos + self.side * 11 + ( sin( self.heading ) * 11, cos( self.heading ) * -11, ( self.step % 2 ) * 2 );
            self.cat moveto( self.foot, 0.1 );
            self.cat rotateto( ( 0, self.heading, -7 ), 0.1 );
            wait 0.1;
        }
        if ( isdefined( self.cat ) )
        {
            self.cat rotateto( ( 0, self.yaw, 0 ), 0.15 );
            wait max( 0.15, ( self.until - gettime() ) * 0.001 );
        }
    }

    fx_timed( "wa_spirit_burst", self.pos + ( 0, 0, 8 ), 1.5 );

    if ( isdefined( self.cat ) )
    {
        self.cat delete();
    }

    level.wa_cats--;
}

// ---------------------------------------------------------------- Scarab weapon
// A charged arrow leaves a cyclone that chases enemies for 3 seconds. It costs
// 3 rounds, taken only from the bow that was charged. Either trigger does it.

function private scarab_clear()
{
    self.wa_sc_start_l = undefined;
    self.wa_sc_start_r = undefined;
    self.wa_sc_ready_l = undefined;
    self.wa_sc_ready_r = undefined;
    self.wa_sc_clip_l = 0;
    self.wa_sc_clip_r = 0;
    self.wa_sc_made = 0;
}

function private scarab_clip( hand )
{
    if ( istrue( self.wa_sc_pair ) )
    {
        return self getweaponammoclip( self.currentweapon, hand );
    }

    return self getweaponammoclip( self.currentweapon );
}

function private scarab_draw()
{
    if ( !self.wa_sc_pair )
    {
        self.wa_sc_start_l = gettime();
        self.wa_sc_clip_l = self scarab_clip( "left" );
        return;
    }

    if ( !isdefined( self.wa_sc_start_l ) && self attackbuttonpressed() )
    {
        self.wa_sc_start_l = gettime();
        self.wa_sc_clip_l = self scarab_clip( "left" );
    }

    if ( !isdefined( self.wa_sc_start_r ) && self adsbuttonpressed( 1 ) )
    {
        self.wa_sc_start_r = gettime();
        self.wa_sc_clip_r = self scarab_clip( "right" );
    }
}

// The charge time is the weapon's own setting.
function private scarab_charged( start )
{
    if ( !isdefined( start ) )
    {
        return 0;
    }

    self.wa_sc_need = 1000;
    self.wa_sc_set = self.currentweapon.weaponcustomsettings;

    if ( isdefined( self.wa_sc_set ) && isdefined( self.wa_sc_set.var_1d9e97f328d5e7be ) )
    {
        self.wa_sc_need = self.wa_sc_set.var_1d9e97f328d5e7be;
    }

    return gettime() - start >= self.wa_sc_need;
}

function private scarab_release()
{
    if ( !scarab_fresh( self.wa_sc_ready_l ) && !scarab_fresh( self.wa_sc_ready_r ) )
    {
        self.wa_sc_made = 0;
    }

    if ( !self.wa_sc_pair || !self attackbuttonpressed() )
    {
        if ( self scarab_charged( self.wa_sc_start_l ) )
        {
            self.wa_sc_ready_l = gettime();
        }

        self.wa_sc_start_l = undefined;
    }

    if ( self.wa_sc_pair && !self adsbuttonpressed( 1 ) )
    {
        if ( self scarab_charged( self.wa_sc_start_r ) )
        {
            self.wa_sc_ready_r = gettime();
        }

        self.wa_sc_start_r = undefined;
    }
}

// The arrow has to land within a second of being let go; a little more here,
// since landing is noticed two frames late.
function private scarab_fresh( ready )
{
    return isdefined( ready ) && gettime() - ready <= 1150;
}

// Which charged bow an arrow that landed belongs to, "" if none. Uses it up.
// self = the player, hand = the hand the game says shot it, if it does
function private scarab_take( hand )
{
    self.wa_sc_l = scarab_fresh( self.wa_sc_ready_l );
    self.wa_sc_r = scarab_fresh( self.wa_sc_ready_r );
    self.wa_sc_hand = "";

    if ( self.wa_sc_l && self.wa_sc_r )
    {
        self.wa_sc_hand = "left";

        if ( isdefined( hand ) && hand == "right" )
        {
            self.wa_sc_hand = "right";
        }
        else if ( ( !isdefined( hand ) || hand != "left" ) && self.wa_sc_clip_r - self scarab_clip( "right" ) > self.wa_sc_clip_l - self scarab_clip( "left" ) )
        {
            self.wa_sc_hand = "right";
        }
    }
    else if ( self.wa_sc_l )
    {
        self.wa_sc_hand = "left";
    }
    else if ( self.wa_sc_r )
    {
        self.wa_sc_hand = "right";
    }

    if ( self.wa_sc_hand == "left" )
    {
        self.wa_sc_ready_l = undefined;
    }
    else if ( self.wa_sc_hand == "right" )
    {
        self.wa_sc_ready_r = undefined;
    }

    return self.wa_sc_hand;
}

function private scarab_shot( projectile )
{
    projectile.wa_weapon = self.currentweapon;
    projectile thread scarab_track( self );
}

// self = the arrow. Remember where it is until it lands or is gone.
function private scarab_track( owner )
{
    level endon( #"game_ended" );
    self.wa_job = spawnstruct();
    self.wa_job.owner = owner;
    self.wa_job.weapon = self.wa_weapon;
    self.wa_job.arrow = self;
    self.wa_job.hand = self.wa_hand;
    self.wa_job.pos = self.origin;
    self.wa_job thread scarab_wait();
}

function private scarab_wait()
{
    level endon( #"game_ended" );
    self.until = gettime() + 3000;
    self.still = 0;

    while ( isdefined( self.arrow ) && self.still < 2 && gettime() < self.until )
    {
        if ( distance( self.arrow.origin, self.pos ) < 1 )
        {
            self.still++;
        }
        else
        {
            self.still = 0;
        }

        self.pos = self.arrow.origin;

        // a second report can still take the hand back
        self.hand = self.arrow.wa_hand;
        waitframe();
    }

    // same rule as the game: only where enemies could walk to
    self.ground = getclosestpointonnavmesh( self.pos );

    if ( !isdefined( self.owner ) || !isalive( self.owner ) || !isdefined( self.ground ) || distance( self.ground, self.pos ) > 96 || !self.owner holds( "sat_ww_scarab_zm" ) )
    {
        return;
    }

    self.hand = self.owner scarab_take( self.hand );

    if ( self.hand == "" )
    {
        return;
    }

    if ( istrue( self.owner.wa_sc_pair ) )
    {
        self.owner setweaponammoclip( self.weapon, int( max( self.owner getweaponammoclip( self.weapon, self.hand ) - 3, 0 ) ), self.hand );
        used( "scarab_cyclones_" + self.hand );
    }
    else
    {
        self.owner setweaponammoclip( self.weapon, int( max( self.owner getweaponammoclip( self.weapon ) - 3, 0 ) ) );
    }

    self.pos = self.ground;

    // both bows at once: the second cyclone starts beside the first
    if ( self.owner.wa_sc_made > 0 )
    {
        self.pos = self.pos + anglestoright( self.owner.angles ) * 24;
    }

    self.owner.wa_sc_made++;
    self scarab_damage();
    self thread scarab_cyclone();
    used( "scarab_cyclones" );
}

function private scarab_damage()
{
    self.damage = 1000;

    if ( !utility::issharedfuncdefined( #"zombie", #"get_pap_level" ) )
    {
        return;
    }

    self.pap = self.owner utility::callsharedfunc( #"zombie", #"get_pap_level", self.weapon );

    if ( !isdefined( self.pap ) )
    {
        return;
    }

    if ( self.pap == 1 )
    {
        self.damage = 2000;
    }
    else if ( self.pap == 2 )
    {
        self.damage = 13000;
    }
    else if ( self.pap == 3 )
    {
        self.damage = 34000;
    }
    else if ( self.pap == 4 )
    {
        self.damage = 45000;
    }
}

function private scarab_cyclone()
{
    level endon( #"game_ended" );
    self.ent = spawn( "script_model", self.pos );

    if ( !isdefined( self.ent ) )
    {
        return;
    }

    // the spinning fire tornado of the Wildfire field upgrade, there on every map
    // Keep the damage centre on the original path. Let the visible column
    // curl around it while idle, then centre it on the chase.
    self.ent setmodel( "tag_origin" );
    self.column = spawn( "script_model", self.pos );
    if ( !isdefined( self.column ) )
        self.column = self.ent;
    self.column setmodel( "tag_origin_firestorm" );
    self.lit = self.column show( "particle", "particle" );
    self.drift = randomfloatrange( 0, 360 );
    if ( self.column != self.ent )
        self thread scarab_swirl();
    note( "scarab_tornado_shown", self.lit );
    self.spinning = 0;
    fx_timed( "wa_cyclone_start", self.pos, 2 );
    self.tick = 0;
    wait 0.35;

    while ( self.tick < 6 && isdefined( self.owner ) && isdefined( self.ent ) )
    {
        self scarab_catch();
        self.hits = hurt_radius( self.owner, self.ent.origin, 96, self.damage, "MOD_SPECIAL_KILL", self.weapon );
        self scarab_chase();
        self.tick++;
        wait 0.5;
    }

    if ( isdefined( self.ent ) )
    {
        self notify( #"wa_swirl_done" );
        if ( isdefined( self.column ) )
        {
            self.column show( "particle", "off" );
            if ( self.column != self.ent )
                self.column delete();
        }
        fx_timed( "wa_cyclone_end", self.ent.origin, 2 );
        waitframe();

        if ( isdefined( self.ent ) )
        {
            self.ent delete();
        }
    }
}

// Up to four normal enemies the next hit would kill are spun round first, as in
// the real one. can_hurt() skips them while they spin.
function private scarab_catch()
{
    self.list = getaiarrayinradius( self.ent.origin, 96 );
    self.i = 0;

    while ( isdefined( self.list ) && self.i < self.list.size && self.spinning < 4 )
    {
        self.ai = self.list[ self.i ];
        self.i++;

        if ( can_hurt( self.ai, self.owner ) && isagent( self.ai ) && isdefined( self.ai.aicategory ) && self.ai.aicategory == "normal" && self.ai.health <= self.damage && self.ai utility::function_4c656524ecb504d6( "scarab_cyclone_spin" ) )
        {
            self.spinning++;
            self.ai.wa_spin = self;
            self.ai thread scarab_spin();
        }
    }
}

// self = the enemy, self.wa_spin = the cyclone
function private scarab_spin()
{
    level endon( #"game_ended" );
    self endon( #"death" );
    self.wa_spin_owner = self.wa_spin.owner;
    self.wa_spin_weapon = self.wa_spin.weapon;
    self.wa_spin_pos = self.wa_spin.pos;
    self thread scarab_spin_end();
    self thread namespace_9d8e359c3b1041e5::animscripted_sharedfunc( "scarab_cyclone_spin", "wa_spin_done", undefined, undefined, "wa_spin_animating" );
    wait 1.2;
    self.wa_spin.spinning--;
    self.wa_spin = undefined;

    if ( isdefined( self.wa_spin_owner ) )
    {
        self.forceannihilate = 1;
        self dodamage( self.maxhealth, self.wa_spin_pos, self.wa_spin_owner, self.wa_spin_owner, "MOD_SPECIAL_KILL", self.wa_spin_weapon, "torso_upper" );
    }
}

// Killed by something else while spinning: free its place.
function private scarab_spin_end()
{
    level endon( #"game_ended" );
    self waittill( #"death" );

    if ( isdefined( self ) && isdefined( self.wa_spin ) )
    {
        self.wa_spin.spinning--;
        self.wa_spin = undefined;
    }
}

function private scarab_swirl()
{
    level endon( #"game_ended" );
    self endon( #"wa_swirl_done" );
    while ( isdefined( self.column ) && isdefined( self.ent ) )
    {
        self.drift += 18;
        self.width = 14;
        if ( isdefined( self.prey ) )
            self.width = 4;
        self.column moveto( self.ent.origin + ( cos( self.drift ) * self.width, sin( self.drift ) * self.width, 0 ), 0.1 );
        self.column rotateto( ( 0, self.drift * 2, 0 ), 0.1 );
        wait 0.1;
    }
}

function private scarab_chase()
{
    self.list = getaiarrayinradius( self.ent.origin, 192 );
    self.i = 0;
    self.best = 192;
    self.prey = undefined;

    while ( isdefined( self.list ) && self.i < self.list.size )
    {
        self.ai = self.list[ self.i ];
        self.i++;

        if ( can_hurt( self.ai, self.owner ) && distance( self.ai.origin, self.ent.origin ) < self.best )
        {
            self.best = distance( self.ai.origin, self.ent.origin );
            self.prey = self.ai;
        }
    }

    if ( isdefined( self.prey ) && self.best > 1 )
    {
        self.ent moveto( self.prey.origin, max( self.best / 48, 0.05 ) );
    }
}

// ---------------------------------------------------------------- Jotunn Star
// Kills charge it by 4. At 40 or more, a heavy swing throws a fireball for 40
// charge. The combo finisher blasts 4750 around where it lands.

function private on_killed( params )
{
    if ( isdefined( level.wa_mantis ) && level.wa_mantis && isdefined( params ) && isplayer( params.eattacker ) )
    {
        level.wa_gun = params.sweapon;

        if ( is_sundergat() )
        {
            self sundergat_soul( params.vdir, params.eattacker );
        }
    }

    if ( !isdefined( level.wa_locust ) || !level.wa_locust || !isdefined( params ) || !isplayer( params.eattacker ) || !isdefined( params.sweapon ) )
    {
        return;
    }

    if ( params.sweapon.basename == "sat_ww_locust_zm" )
    {
        params.eattacker jotunn_charge( 4 );
    }
}

function private jotunn_charge( amount )
{
    if ( !isdefined( self.wa_js_charge ) )
    {
        self.wa_js_charge = 0;
    }

    self.wa_js_charge = clamp( self.wa_js_charge + amount, 0, 100 );

    if ( !self holds( "sat_ww_locust_zm" ) )
        return;
    self.wa_js_tail = "";
    if ( is_pap( self, self.currentweapon ) )
        self.wa_js_tail = "_pap";

    if ( self.wa_js_charge >= 100 )
    {
        self.wa_js_shown = self utility::function_32b24db3127bff40( "ww_locust_charge", "max_charge" + self.wa_js_tail );
    }
    else if ( self.wa_js_charge >= 80 )
    {
        self.wa_js_shown = self utility::function_32b24db3127bff40( "ww_locust_charge", "high_charge" + self.wa_js_tail );
    }
    else if ( self.wa_js_charge >= 40 )
    {
        self.wa_js_shown = self utility::function_32b24db3127bff40( "ww_locust_charge", "low_charge" + self.wa_js_tail );
    }
    else
    {
        self.wa_js_shown = self utility::function_32b24db3127bff40( "ww_locust_charge", "no_charge" + self.wa_js_tail );
    }
}

function private watch_heavy_melee()
{
    level endon( #"game_ended" );
    self endon( #"disconnect" );
    self endon( #"wa_restart" );

    while ( true )
    {
        self waittill( #"heavy_melee_start" );

        if ( !level.wa_locust || !self holds( "sat_ww_locust_zm" ) )
        {
            continue;
        }

        self waittill( #"melee_fired" );

        if ( !self holds( "sat_ww_locust_zm" ) || !isdefined( self.wa_js_charge ) || self.wa_js_charge < 40 )
        {
            continue;
        }

        self.wa_js_dir = anglestoforward( self getplayerangles() );
        self.wa_js_from = self getvieworigin() + self.wa_js_dir * 25;
        self.wa_js_ball = weapon_utility::_magicbullet( makeweapon( "sat_ww_locust_fireball" ), self.wa_js_from, self.wa_js_from + self.wa_js_dir * 5000, self );
        self jotunn_charge( -40 );
        used( "jotunn_fireballs" );
    }
}

function private watch_finisher()
{
    level endon( #"game_ended" );
    self endon( #"disconnect" );
    self endon( #"wa_restart" );

    while ( true )
    {
        self waittill( #"hash_644acb9daca14c49" );

        if ( !level.wa_locust || !self holds( "sat_ww_locust_zm" ) )
        {
            continue;
        }

        self waittill( #"melee_fired" );

        if ( !self holds( "sat_ww_locust_zm" ) )
        {
            continue;
        }

        self.wa_js_dir = anglestoforward( self getplayerangles() );
        self.wa_js_hit = trace::ray_trace( self geteye() + self.wa_js_dir * 15, self geteye() + self.wa_js_dir * 128, self );
        self.wa_js_pos = self geteye() + self.wa_js_dir * 128;

        if ( isdefined( self.wa_js_hit ) && isdefined( self.wa_js_hit[ "position" ] ) )
        {
            self.wa_js_pos = self.wa_js_hit[ "position" ];
        }

        // Flash at contact, then a larger fire burst on the upgraded finisher.
        fx_timed( "wa_fire_impact", self.wa_js_pos, 0.6 );
        if ( is_pap( self, self.currentweapon ) )
            fx_timed( "wa_cyclone_start", self.wa_js_pos, 1 );

        self.wa_js_n = hurt_radius( self, self.wa_js_pos, 96, 4750, "MOD_FIRE", self.currentweapon );
        used( "jotunn_finishers" );
    }
}

// ---------------------------------------------------------------- Necrofluid Gauntlet
// Spikes stay where they land (up to 9, within 1200 units). Reloading calls
// them back: 1050 to up to 3 enemies on the way, and each returns a round.
// Pack-a-Punched, the alternate fire blows them up first.
// Claw hits heal 10. A returning spike heals 5 for each enemy it went through.
// Healing past full health goes into the game's own overheal, at most 100 extra.

function private gauntlet_stuck( owner )
{
    self endon( #"death" );
    self.wa_owner = owner;
    self waittill( #"missile_stuck", stuckto );
    self gauntlet_plant( stuckto );
}

function private gauntlet_pierce( owner )
{
    self endon( #"death" );
    self.wa_count = 0;

    while ( self.wa_count < 3 )
    {
        self waittill( #"projectile_impact_ai", ai );
        self.wa_count++;

        if ( isdefined( ai ) && isalive( ai ) && ( self.wa_count >= 3 || ( isdefined( ai.aicategory ) && ai.aicategory == "boss" ) ) )
        {
            self gauntlet_plant( ai );
            return;
        }
    }
}

// self = the enemy
function private on_hurt( params )
{
    if ( !isdefined( level.wa_firefly ) || !level.wa_firefly || !isdefined( params ) || !isdefined( params.smeansofdeath ) || params.smeansofdeath != "MOD_MELEE" )
    {
        return;
    }

    if ( !isplayer( params.eattacker ) || !isdefined( params.objweapon ) || !isdefined( params.objweapon.basename ) || params.objweapon.basename != "sat_ww_firefly_zm" )
    {
        return;
    }

    params.eattacker gauntlet_heal( 10 );
}

function private gauntlet_heal( amount )
{
    if ( !isalive( self ) || !utility::issharedfuncdefined( #"health", #"hash_291dc25cfb86af01" ) )
    {
        return;
    }

    self.wa_gl_healed = self utility::callsharedfunc( #"health", #"hash_291dc25cfb86af01", self, "sat_ww_firefly_zm", amount );

    if ( istrue( self.wa_gl_healed ) )
    {
        note( "gauntlet_health_after_heal", self.health );
        used( "gauntlet_heals" );
        if ( self holds( "sat_ww_firefly_zm" ) && !isdefined( self.wa_gl_switch ) )
            self thread gauntlet_heal_glow();
    }
}

function private gauntlet_heal_glow()
{
    self notify( #"wa_heal_glow" );
    self endon( #"wa_heal_glow" );
    level endon( #"game_ended" );
    self endon( #"disconnect" );
    self.wa_heal_lit = 1;
    self show( "lightray_fx", "on" );
    wait 2;
    self.wa_heal_lit = undefined;
    self show( "lightray_fx", "off" );
}

// self = the projectile, replaced by a spike that can be called back
function private gauntlet_plant( target )
{
    if ( isdefined( self.wa_planted ) || !isdefined( self.wa_owner ) )
    {
        return;
    }

    self.wa_planted = 1;
    self.wa_spike = spawn( "script_model", self.origin );

    if ( !isdefined( self.wa_spike ) )
    {
        return;
    }

    self.wa_spike.angles = self.angles;
    // Scarab also registers Firefly's world models in its network model list.
    self.wa_spike.wa_tail = "";
    if ( self.wa_pap )
        self.wa_spike.wa_tail = "_pap";
    self.wa_model = "wpn_sat_wm_ww_firefly_spike" + self.wa_spike.wa_tail;
    if ( getdvar( "g_mapname", "" ) == "zm_sat_scarab" && modelexists( self.wa_model ) )
    {
        self.wa_spike setmodel( self.wa_model );
        if ( self.wa_spike show( "vfx", "active" + self.wa_spike.wa_tail ) )
            used( "gauntlet_native_spike" );
    }
    else
        self.wa_spike setmodel( "wpn_sat_vm_ww_firefly_spike" );
    self.wa_spike.wa_owner = self.wa_owner;
    self.wa_spike.wa_passed = 0;

    // enemies hit on the way out count towards the healing as well
    if ( isdefined( self.wa_count ) )
    {
        self.wa_spike.wa_passed = int( min( self.wa_count, 3 ) );
    }

    if ( isdefined( target ) && isent( target ) && isai( target ) && isalive( target ) )
    {
        self.wa_spike.wa_target = target;
        self.wa_spike linkto( target );
    }

    self.wa_owner gauntlet_add( self.wa_spike );
    self thread remove_soon();
}

function private remove_soon()
{
    waitframe();

    if ( isdefined( self ) )
    {
        self delete();
    }
}

function private gauntlet_add( spike )
{
    if ( !isdefined( self.wa_gl_spikes ) )
    {
        self.wa_gl_spikes = [];
    }

    self.wa_gl_spikes[ self.wa_gl_spikes.size ] = spike;
    self gauntlet_tidy();
    used( "gauntlet_spikes" );
}

// Drops spikes that are gone or too far away, and the oldest above 9.
function private gauntlet_tidy()
{
    self.wa_gl_keep = [];
    self.wa_gl_i = 0;

    while ( self.wa_gl_i < self.wa_gl_spikes.size )
    {
        if ( isdefined( self.wa_gl_spikes[ self.wa_gl_i ] ) )
        {
            if ( distance( self.wa_gl_spikes[ self.wa_gl_i ].origin, self.origin ) > 1200 || self.wa_gl_spikes.size - self.wa_gl_i > 9 )
            {
                self.wa_gl_spikes[ self.wa_gl_i ] delete();
            }
            else
            {
                self.wa_gl_keep[ self.wa_gl_keep.size ] = self.wa_gl_spikes[ self.wa_gl_i ];
            }
        }

        self.wa_gl_i++;
    }

    self.wa_gl_spikes = self.wa_gl_keep;
}

// Reload = recall. Also lets you reload with spikes out and no reserve ammo.
function private watch_gauntlet()
{
    level endon( #"game_ended" );
    self endon( #"disconnect" );
    self endon( #"wa_restart" );
    self.wa_gl_reloading = 0;
    self.wa_gl_allowed = 0;
    self.wa_gl_next = 0;

    while ( true )
    {
        wait 0.1;

        if ( !level.wa_firefly || !isdefined( self.wa_gl_spikes ) )
        {
            continue;
        }

        if ( gettime() > self.wa_gl_next )
        {
            self gauntlet_tidy();
            self.wa_gl_next = gettime() + 500;
        }

        self.wa_gl_want = self.wa_gl_spikes.size > 0 && self holds( "sat_ww_firefly_zm" );

        if ( self.wa_gl_want != self.wa_gl_allowed )
        {
            self.wa_gl_allowed = self.wa_gl_want;
            self val::set( "wa_gauntlet", "allow_reload_without_reserve_ammo", self.wa_gl_want );
        }

        if ( !self.wa_gl_want || !self isreloading() )
        {
            self.wa_gl_reloading = 0;
            continue;
        }

        if ( !self.wa_gl_reloading )
        {
            self.wa_gl_reloading = 1;
            self gauntlet_release( 0 );
            used( "gauntlet_recalls" );
        }
    }
}

// Alternate fire once Pack-a-Punched. Ignored right after a spike shot.
function private gauntlet_overload()
{
    if ( !isdefined( self.wa_gl_spikes ) || self.wa_gl_spikes.size == 0 )
    {
        return;
    }

    if ( isdefined( self.wa_gl_shot ) && gettime() - self.wa_gl_shot < 100 )
    {
        return;
    }

    if ( !utility::issharedfuncdefined( #"zombie", #"get_pap_level" ) )
    {
        return;
    }

    self.wa_gl_pap = self utility::callsharedfunc( #"zombie", #"get_pap_level", self.currentweapon );

    if ( isdefined( self.wa_gl_pap ) && self.wa_gl_pap > 0 )
    {
        self gauntlet_release( 1 );
        used( "gauntlet_overloads" );
    }
}

function private gauntlet_release( explode )
{
    self.wa_gl_i = 0;

    while ( self.wa_gl_i < self.wa_gl_spikes.size )
    {
        if ( isdefined( self.wa_gl_spikes[ self.wa_gl_i ] ) )
        {
            self.wa_gl_spikes[ self.wa_gl_i ].wa_delay = 0.05 + self.wa_gl_i * 0.2;
            self.wa_gl_spikes[ self.wa_gl_i ].wa_explode = explode;
            self.wa_gl_spikes[ self.wa_gl_i ].wa_weapon = self.currentweapon;
            self.wa_gl_spikes[ self.wa_gl_i ] thread gauntlet_return();
        }

        self.wa_gl_i++;
    }

    self.wa_gl_spikes = [];
}

// self = a spike
function private gauntlet_return()
{
    level endon( #"game_ended" );
    self endon( #"death" );
    wait self.wa_delay;

    if ( self islinked() )
    {
        self unlink();
    }

    if ( self.wa_explode && isdefined( self.wa_owner ) )
    {
        self.wa_boom = self.wa_owner launchgrenade( "sat_ww_firefly_liquid_zm", self.origin + ( 0, 0, 5 ), ( 0, 0, 0 ) );
        waitframe();

        if ( isdefined( self.wa_boom ) )
        {
            self.wa_boom detonate( self.wa_owner );
        }
    }

    if ( isdefined( self.wa_owner ) && isalive( self.wa_owner ) )
    {
        self.wa_goal = self.wa_owner getvieworigin() - ( 0, 0, 8 );
        if ( self show( "vfx", "trail" + self.wa_tail ) )
        {
            self show( "fx_aux", "back_trace" + self.wa_tail );
            used( "gauntlet_native_recall" );
        }
        else
        {
            // The Dark Flare impact can loop. Delete its carrier after the flash.
            fx_timed( "wa_recall", self.origin, 0.25 );
        }
        self.wa_hits = 0;

        if ( isdefined( self.wa_target ) && can_hurt( self.wa_target, self.wa_owner ) )
        {
            self.wa_target knock_down( self.wa_target.origin );
            self.wa_target dodamage( 1050, self.origin, self.wa_owner, undefined, undefined, self.wa_weapon );
            self.wa_hits = 1;
        }

        level.wa_hl_skip = self.wa_target; // already hit just above
        self.wa_more = hurt_line( self.wa_owner, self.origin, self.wa_goal, 32, 1050, undefined, self.wa_weapon, 3 - self.wa_hits );
        level.wa_hl_skip = undefined;
        self.wa_heal = self.wa_passed + self.wa_hits;

        if ( self.wa_heal < 3 )
        {
            self.wa_heal = int( min( self.wa_heal + self.wa_more, 3 ) );
        }

        if ( self.wa_heal > 0 )
        {
            self.wa_owner gauntlet_heal( self.wa_heal * 5 );
        }

        // A delayed recall can finish after a swap. Hide the returning model
        // before it reaches the new weapon, but still award ammo and healing.
        // Track the moving muzzle without changing the damage trace or ammo timing.
        self.wa_steps = 5;
        while ( self.wa_steps > 0 && isdefined( self.wa_owner ) && isalive( self.wa_owner ) )
        {
            if ( !self.wa_owner holds( "sat_ww_firefly_zm" ) || isdefined( self.wa_owner.wa_gl_switch ) )
                break;
            self.wa_dest = self.wa_owner getvieworigin() + rotatevector( ( 18, -2, -4 ), self.wa_owner getplayerangles() );
            if ( self.wa_owner getcamerathirdperson() && self.wa_owner tagexists( "tag_flash" ) )
                self.wa_dest = self.wa_owner gettagorigin( "tag_flash", 1 );
            self moveto( self.wa_dest, self.wa_steps * 0.05 );
            wait 0.05;
            self.wa_steps--;
        }

        if ( isdefined( self.wa_owner ) && isalive( self.wa_owner ) && self.wa_owner hasweapon( self.wa_weapon ) )
        {
            self gauntlet_ammo();
        }
    }

    self delete();
}

function private gauntlet_ammo()
{
    if ( self.wa_owner getweaponammoclip( self.wa_weapon ) < weaponclipsize( self.wa_weapon ) )
    {
        self.wa_owner setweaponammoclip( self.wa_weapon, self.wa_owner getweaponammoclip( self.wa_weapon ) + 1 );
        return;
    }

    self.wa_owner setweaponammostock( self.wa_weapon, self.wa_owner getweaponammostock( self.wa_weapon ) + 1 );
}

