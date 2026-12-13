#include "attack_demo.h"


using Debug = ConditionalDebug<true, "main">;


void __cheri_compartment("main") entry()
{
    
    Debug::log("Starting Demo!!");

    while (1)
    {
        net_poll();
    }
    

}
