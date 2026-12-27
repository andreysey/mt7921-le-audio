"""Adds TEST ONLY switches to t0 (original), t1 (patch v1), t2 (patch v2) and makes fast copies t0f, t1f, t2f."""
import shutil
for d in ('t0','t1','t2'):
    p=d+'/hci_event.c';s=open(p).read();a='\tevent = hdr->evt;\n\tif (!event) {';assert s.count(a)==1
    s=s.replace(a,'''	/* TEST ONLY: lose or delay the confirmation of a disconnect */
	if (hdr->evt == HCI_EV_DISCONN_COMPLETE &&
	    (test_drop_cis > 0 || test_drop_acl > 0 || test_late_cis > 0) &&
	    skb->len >= sizeof(*hdr) + 3) {
		struct hci_conn *c;
		int t;

		hci_dev_lock(hdev);
		c = hci_conn_hash_lookup_handle(hdev,
				get_unaligned_le16(skb->data + sizeof(*hdr) + 1));
		t = c ? c->type : -1;
		hci_dev_unlock(hdev);
		if (t == CIS_LINK && test_late_cis > 0) {
			test_late_cis--;
			bt_dev_warn(hdev, "TEST: CIS confirmation 600 ms late");
			msleep(600);
		} else if ((t == CIS_LINK && test_drop_cis > 0) ||
			   (t == LE_LINK && test_drop_acl > 0)) {
			if (t == CIS_LINK)
				test_drop_cis--;
			else
				test_drop_acl--;
			bt_dev_warn(hdev, "TEST: dropping disconnect event");
			goto done;
		}
	}

'''+a).replace('void hci_event_packet(','static int test_drop_cis, test_drop_acl, test_late_cis;\nmodule_param(test_drop_cis, int, 0644);\nmodule_param(test_drop_acl, int, 0644);\nmodule_param(test_late_cis, int, 0644);\n\nvoid hci_event_packet(',1)
    open(p,'w').write(s); shutil.copytree(d,d+'f')
    p=d+'f/hci_sync.c';s=open(p).read();i=s.rindex('\n#include');j=s.index('\n',i+1)
    s=s[:j]+'\n#undef HCI_CMD_TIMEOUT\n#define HCI_CMD_TIMEOUT msecs_to_jiffies(400) /* TEST ONLY */'+s[j:]
    s=s.replace('msecs_to_jiffies(5000)','msecs_to_jiffies(1000)');open(p,'w').write(s)
