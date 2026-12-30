// Ultra Weapon Gums
//   Hidden Power : the held weapon becomes Ultra rarity (the game stops at Legendary).
//   Fully Packed : the held weapon becomes Pack-a-Punch level 4 (the game stops at 3).
//
// Kronos-compiled scripts lose weapons and method results kept in local
// variables, so everything here lives on self.uwg_* or level.uwg_*, or is
// passed straight on as an argument.
// Diagnostics: kronos\ultra_weapon_gums\state.json (the last check and use).

#using script_35ea2ad71d73089b; // killstreakdeploy
#using script_6ed201c5af7d130e; // zombie_damage
#using script_aa3bac81ad4fc8e;  // bgb
#using scripts\common\weapon;
#using scripts\mp\loot\common_item_weapon;
#using scripts\mp\pack_a_punch;

#namespace zm_ultra_weapon_gums;

// ---- Settings ----
// The one weapon Fully Packed stops at level 3: the Jotunn Star.
function private is_level_3_only( weapon ) { return isdefined( weapon.basename ) && weapon.basename == "sat_ww_locust_zm"; }

function private autoexec init()
{
    level thread hook_gums();
}

function private store( key, value )
{
    nengine_store_set( "ultra_weapon_gums", key, value );
    nengine_store_save( "ultra_weapon_gums", "state" );
}

function private hook_gums()
{
    level.uwg_tries = 0;

    // The game registers its gums while the match loads.
    while ( level.uwg_tries < 480 )
    {
        if ( isdefined( level.bgb ) && isdefined( level.bgb[ "hidden_power" ] ) && isdefined( level.bgb[ "fully_packed" ] ) && isdefined( level.bgb[ "hidden_power" ].activation_func ) && isdefined( level.bgb[ "fully_packed" ].activation_func ) )
        {
            level.bgb[ "hidden_power" ].validation_func = &hidden_power_check;
            level.bgb[ "hidden_power" ].activation_func = &hidden_power_use;
            level.bgb[ "fully_packed" ].validation_func = &fully_packed_check;
            level.bgb[ "fully_packed" ].activation_func = &fully_packed_use;
            store( "hooked", 1 );
            return;
        }

        level.uwg_tries++;
        wait 0.25;
    }

    store( "hooked", 0 );
}

// Why the held weapon (self.uwg_w) can't be used, or "" when it can.
// These are the checks both gums make in the game. self = player.
function private refuse_reason( other_gum )
{
    if ( !isdefined( self.uwg_w ) )
    {
        return "no weapon";
    }

    if ( self isswitchingweapon() )
    {
        return "switching weapons";
    }

    if ( istrue( weapon::isfistweapon( self.uwg_w ) ) )
    {
        return "fists";
    }

    if ( istrue( weapon::iskillstreakweapon( self.uwg_w ) ) || istrue( killstreakdeploy::function_9670f0716ada309b( self.uwg_w.basename ) ) )
    {
        return "killstreak weapon";
    }

    if ( self bgb::is_active( other_gum ) )
    {
        return "other gum active";
    }

    return "";
}

// Records the result of a check and returns whether the gum may be used.
function private finish_check( gum )
{
    store( gum + "_check", self.uwg_reason == "" ? "allowed" : self.uwg_reason );
    return self.uwg_reason == "";
}

// ---- Hidden Power ----
function hidden_power_check()
{
    self.uwg_w = self getcurrentweapon();
    self.uwg_reason = self refuse_reason( "fully_packed" );

    if ( self.uwg_reason == "" && istrue( weapon::iswonderweapon( self.uwg_w ) ) )
    {
        self.uwg_reason = "wonder weapon";
    }

    if ( self.uwg_reason == "" )
    {
        // function_fb81bd2fe070faa6 = weapon rarity: 4 Legendary, 5 Ultra.
        self.uwg_rarity = self item_weapon::function_fb81bd2fe070faa6( self.uwg_w );
        store( "hidden_power_rarity_before", self.uwg_rarity ?? -1 );

        if ( isdefined( self.uwg_rarity ) && self.uwg_rarity >= 5 )
        {
            self.uwg_reason = "already ultra";
        }
    }

    return self finish_check( "hidden_power" );
}

function hidden_power_use()
{
    // function_40e1cbd0e1f47d1a = set weapon rarity.
    self item_weapon::function_40e1cbd0e1f47d1a( self getcurrentweapon(), 5 );
    wait 0.1;
    self.uwg_rarity = self item_weapon::function_fb81bd2fe070faa6( self getcurrentweapon() );
    store( "hidden_power_rarity_after", self.uwg_rarity ?? -1 );
}

// ---- Fully Packed ----
function private set_target_level()
{
    self.uwg_target = 4;

    if ( is_level_3_only( self.uwg_w ) )
    {
        self.uwg_target = 3;
    }
}

function fully_packed_check()
{
    self.uwg_w = self getcurrentweapon();
    self.uwg_reason = self refuse_reason( "hidden_power" );

    // The game's own can_pap() refuses level 3 weapons in normal modes, so only
    // ask whether the weapon can be packed at all.
    if ( self.uwg_reason == "" && !istrue( pack_a_punch::get_supports_pap( self.uwg_w ) ) )
    {
        self.uwg_reason = "weapon can't be packed";
    }

    if ( self.uwg_reason == "" )
    {
        self set_target_level();
        self.uwg_level = self pack_a_punch::get_pap_level( self.uwg_w );
        store( "fully_packed_level_before", self.uwg_level ?? -1 );

        if ( isdefined( self.uwg_level ) && self.uwg_level >= self.uwg_target )
        {
            self.uwg_reason = "already at max level";
        }
    }

    return self finish_check( "fully_packed" );
}

function fully_packed_use()
{
    self.uwg_w = self getcurrentweapon();
    self set_target_level();
    self.uwg_level = self pack_a_punch::get_pap_level( self.uwg_w ) ?? 0;

    if ( self.uwg_level < 3 )
    {
        // Same call as the game's gum.
        self.uwg_w = self pack_a_punch::pap_weapon( self.uwg_w, self.uwg_level, undefined, undefined, undefined, undefined, undefined, 3 );
        wait 0.1;
    }

    // Level 4 is a separate step from 3, as at the machine: each step only
    // removes the attachment of the level right below it.
    if ( self.uwg_target >= 4 && isdefined( self.uwg_w ) && self hasweapon( self.uwg_w ) )
    {
        self fill_pap4_attachment();
        self fill_pap4_damage();
        self.uwg_w = self pack_a_punch::pap_weapon( self.uwg_w, 3, undefined, undefined, undefined, undefined, undefined, 4 );
        wait 0.1;
    }

    self.uwg_level = self pack_a_punch::get_pap_level( self.uwg_w );
    store( "fully_packed_level_after", self.uwg_level ?? -1 );
}

// Weapons without a level 4 attachment keep their level 3 one.
function private fill_pap4_attachment()
{
    // var_1616e6fbba9a722d = the weapon's key; var_6ec5e9b28d8ba1f4 = its first pack attachment.
    self.uwg_key = self.uwg_w.var_1616e6fbba9a722d;

    if ( !isdefined( self.uwg_key ) || !isdefined( level.weaponmetadata ) || !isdefined( level.weaponmetadata[ self.uwg_key ] ) )
    {
        return;
    }

    if ( isdefined( level.weaponmetadata[ self.uwg_key ].zombiepap4attachment ) || !isdefined( level.weaponmetadata[ self.uwg_key ].var_6ec5e9b28d8ba1f4 ) )
    {
        return;
    }

    level.weaponmetadata[ self.uwg_key ].zombiepap4attachment = level.weaponmetadata[ self.uwg_key ].var_6ec5e9b28d8ba1f4 + 3;
}

// A weapon with its own damage multiplier for level 3 but none for level 4 would
// get weaker, so it gets one a third higher, the Ray Gun's usual step.
function private fill_pap4_damage()
{
    // function_dcee44724d9edddd = the weapon's own damage multiplier at a pack level.
    self.uwg_mult3 = zombie_damage::function_dcee44724d9edddd( self.uwg_w, 3 );
    self.uwg_mult4 = zombie_damage::function_dcee44724d9edddd( self.uwg_w, 4 );

    // var_8d5c35acf7442453 = the level 4 multiplier in the weapon's data.
    if ( isdefined( self.uwg_mult3 ) && !isdefined( self.uwg_mult4 ) && isdefined( self.uwg_key ) && isdefined( level.weaponmetadata ) && isdefined( level.weaponmetadata[ self.uwg_key ] ) )
    {
        level.weaponmetadata[ self.uwg_key ].var_8d5c35acf7442453 = self.uwg_mult3 * 4 / 3;
        self.uwg_mult4 = zombie_damage::function_dcee44724d9edddd( self.uwg_w, 4 );
    }

    store( "last_packed_weapon", self.uwg_w.basename ?? "" );
    store( "last_damage_multiplier_level3", self.uwg_mult3 ?? -1 );
    store( "last_damage_multiplier_level4", self.uwg_mult4 ?? -1 );
}
