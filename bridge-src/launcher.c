// Runs neonclock.py as a child so macOS attributes Bluetooth use to this app,
// which declares NSBluetoothAlwaysUsageDescription and so gets a normal consent prompt.
#include <spawn.h>
#include <stdio.h>
#include <stdlib.h>
#include <sys/wait.h>
extern char **environ;
int main(int argc, char **argv) {
    char **args = calloc(argc + 3, sizeof(char *));
    int n = 0;
    args[n++] = PYTHON;
    args[n++] = SCRIPT;
    for (int i = 1; i < argc; i++) args[n++] = argv[i];
    args[n] = NULL;
    pid_t pid;
    if (posix_spawn(&pid, PYTHON, NULL, NULL, args, environ) != 0) { perror("spawn"); return 127; }
    int status = 0;
    waitpid(pid, &status, 0);
    return WIFEXITED(status) ? WEXITSTATUS(status) : 128 + WTERMSIG(status);
}
