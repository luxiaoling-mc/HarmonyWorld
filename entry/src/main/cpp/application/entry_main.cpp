#include <SDL.h>

extern int main_onscripter(int argc, char *argv[]);
extern "C" int main_xsystem4(int argc, char *argv[]);
extern "C" int main_easyrpg(int argc, char* argv[]);
extern int main_mkxpz(int argc, char *argv[]);

int main(int argc, char *argv[])
{
    if (argc < 2) return -1;
    argv++;
    if (!strcmp(argv[0], "ons"))
    {
        argv++;
        return main_onscripter(argc - 2, argv);
    }
    else if(!strcmp( argv[0], "xsys4"))
    {
        return main_xsystem4(argc - 1, argv);
    }
    else if(!strcmp( argv[0], "rm2k"))
    {
        return main_easyrpg(argc - 1, argv);
    }
    else if(!strcmp( argv[0], "mkxpz"))
    {
        return main_mkxpz(argc - 1, argv);
    }
    return -1;
}