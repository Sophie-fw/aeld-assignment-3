
#CROSS_COMPILE  = aarch64-linux-gnu-
CROSS_COMPILE  =
all: writer

writer: writer.o
	$(CROSS_COMPILE )gcc -o writer writer.o

writer.o:
	$(CROSS_COMPILE )gcc -c writer.c

clean:
	-rm -f writer writer.o