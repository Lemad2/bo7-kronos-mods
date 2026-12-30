// Golden Armor Gettin'
// The Armor Gettin' GobbleGum gives Golden Armor (the regenerating kind)
// instead of only a Level III vest and plates.
//
// The game's own activation still runs first, because Golden Armor is a
// Level III vest with the golden upgrade on top.

#using scripts\common\utility;

#namespace zm_golden_armor_gettin;

function private autoexec init()
{
    level thread hook_gum();
}

function private hook_gum()
{
    level endon( #"game_ended" );

    // The game registers its gums while the match loads.
    waited = 0;

    while ( !isdefined( level.bgb ) || !isdefined( level.bgb[ "armor_gettin" ] ) || !isdefined( level.bgb[ "armor_gettin" ].activation_func ) )
    {
        if ( waited >= 120 )
        {
            return;
        }

        wait 0.25;
        waited += 0.25;
    }

    gum = level.bgb[ "armor_gettin" ];

    if ( isdefined( gum.gag_old_activation ) )
    {
        return;
    }

    gum.gag_old_activation = gum.activation_func;
    gum.gag_old_validation = gum.validation_func;
    gum.activation_func = &activation;
    gum.validation_func = &validation;
}

// self = the player using the gum.
function activation()
{
    self [[ level.bgb[ "armor_gettin" ].gag_old_activation ]]();

    if ( self utility::issharedfuncdefined( #"zombie", #"set_golden_armor" ) )
    {
        self utility::callsharedfunc( #"zombie", #"set_golden_armor" );
    }
}

// The game refuses the gum when armor and plates are already full. Without
// Golden Armor there is still something to gain, so allow it then.
function validation()
{
    // Modes that turn normal armor off keep blocking the gum.
    if ( isdefined( level.zm_mode_modifiers ) && istrue( level.zm_mode_modifiers.var_2dc492758425fa76 ) )
    {
        return false;
    }

    // var_a1faa64d8c07872e = the player has Golden Armor.
    if ( !istrue( self.var_a1faa64d8c07872e ) )
    {
        return true;
    }

    old = level.bgb[ "armor_gettin" ].gag_old_validation;

    if ( !isdefined( old ) )
    {
        return true;
    }

    return self [[ old ]]();
}
