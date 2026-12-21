/* The Windows program for the test: leaves a file and shows a window. */
#include <stdio.h>
#include <windows.h>

int WINAPI WinMain(HINSTANCE instance, HINSTANCE previous, LPSTR line, int show)
{
    int bits = (int)sizeof(void *) * 8;
    char name[64], text[160];
    FILE *file;
    (void)instance; (void)previous; (void)line; (void)show;
    sprintf(name, "C:\\hello%d.txt", bits);
    file = fopen(name, "w");
    if (!file) return 1;
    fprintf(file, "%d", bits);
    fclose(file);
    sprintf(text, "This is a %d-bit Windows program,\nand it runs on MekOS.", bits);
    MessageBoxA(NULL, text, "Hello from Windows", MB_OK | MB_ICONINFORMATION);
    return 0;
}
