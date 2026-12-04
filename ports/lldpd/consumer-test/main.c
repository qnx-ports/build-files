/* Lists the local interfaces known to a running lldpd.
 * Usage: consumer <control socket> */
#include <stdio.h>
#include <lldpctl.h>

int main(int argc, char **argv)
{
	if (argc != 2) return 2;
	lldpctl_conn_t *conn = lldpctl_new_name(argv[1], NULL, NULL, NULL);
	if (!conn) return 1;
	lldpctl_atom_t *list = lldpctl_get_interfaces(conn), *iface;
	if (!list) {
		fprintf(stderr, "%s\n", lldpctl_last_strerror(conn));
		lldpctl_release(conn);
		return 1;
	}
	int count = 0;
	lldpctl_atom_foreach(list, iface) {
		printf("interface %s\n",
		    lldpctl_atom_get_str(iface, lldpctl_k_interface_name));
		count++;
	}
	lldpctl_atom_dec_ref(list);
	lldpctl_release(conn);
	return count ? 0 : 1;
}
