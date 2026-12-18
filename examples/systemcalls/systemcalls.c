#include "systemcalls.h"

#include <errno.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <fcntl.h>
#include <unistd.h>

#include <sys/wait.h>

/**
 * @param cmd the command to execute with system()
 * @return true if the command in @param cmd was executed
 *   successfully using the system() call, false if an error occurred,
 *   either in invocation of the system() call, or if a non-zero return
 *   value was returned by the command issued in @param cmd.
*/
bool do_system(const char *cmd)
{
    int err = system(cmd);
    if (err == -1) {
        printf("%s\n",strerror(errno));
        return false;
    }else if (err == 127) {
        printf("No child process could be created");
        return false;
    }
    return true;
}

/**
* @param count -The numbers of variables passed to the function. The variables are command to execute.
*   followed by arguments to pass to the command
*   Since exec() does not perform path expansion, the command to execute needs
*   to be an absolute path.
* @param ... - A list of 1 or more arguments after the @param count argument.
*   The first is always the full path to the command to execute with execv()
*   The remaining arguments are a list of arguments to pass to the command in execv()
* @return true if the command @param ... with arguments @param arguments were executed successfully
*   using the execv() call, false if an error occurred, either in invocation of the
*   fork, waitpid, or execv() command, or if a non-zero return value was returned
*   by the command issued in @param arguments with the specified arguments.
*/

bool do_exec(int count, ...)
{
    va_list args;
    va_start(args, count);
    char * command[count+1];
    int i;
    for(i=0; i<count; i++)
    {
        command[i] = va_arg(args, char *);
    }
    command[count] = NULL;

    int err = 0;

    pid_t child_id = fork();
    if (child_id == 0) { //We are the child
        err = execv(command[0],command);
        if (err == -1) {
            printf("%s\n",strerror(errno));
            exit(err);
        }
        exit(err);
    }

    int waitstatus = 0;

    err = waitpid(child_id, &waitstatus,0);
    if (err == -1) {
        printf("%s\n",strerror(errno));
        return false;
    }

    va_end(args);
    return !WEXITSTATUS(waitstatus);
}

/**
* @param outputfile - The full path to the file to write with command output.
*   This file will be closed at completion of the function call.
* All other parameters, see do_exec above
*/
bool do_exec_redirect(const char *outputfile, int count, ...)
{
    va_list args;
    va_start(args, count);
    char * command[count+1];
    int i;
    for(i=0; i<count; i++)
    {
        command[i] = va_arg(args, char *);
    }
    command[count] = NULL;

    // -- Open file

    int fd = open(outputfile,O_WRONLY|O_CREAT|O_TRUNC,0644);
    if (fd==-1) {
        switch (errno) {
            case 2:
                printf("%s: %s \n",strerror(errno),outputfile);
                break;
            default:
                printf("Error! Code: %d - %s \n",errno, strerror(errno));
                break;
        }
        return 1;
    }

    int err = 0;

    // -- Start new child process

    pid_t childprocessPID = fork();
    if (childprocessPID==0) {
        // We are the child
        err = dup2(fd, 1);
        if (err == -1) { // Unable to redirect to stdout;
            printf("Error! Code: %d - %s \n",errno, strerror(errno));
        }
        close(fd);
        err = execv(command[0],command);
        if (err == -1) { //We shouldn't get here in the first place
            printf("Error! Code: %d - %s \n",errno, strerror(errno));
            exit(err);
        }
        exit(err);
    }
    close(fd);
    int waitstatus = 0;

    err = waitpid(childprocessPID, &waitstatus,0);
    if (err == -1) {
        printf("%s\n",strerror(errno));
        return false;
    }

    va_end(args);
    return !WEXITSTATUS(waitstatus);
}
