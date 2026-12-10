/* Presentation only for the Users Management pages: page header, table search, row actions.
   Elements are moved, never recreated, so their links and handlers keep working. */
jQuery(function ($) {
	var root = $('#main-content.um');
	if (!root.length) { return; }
	var pages = {
		'view-user': ['Users', 'Accounts that can sign in, and what each one may do', 'fa-users'],
		'add-user': ['Add user', 'Create a staff account and give it a role', 'fa-user-plus'],
		'view-rights': ['Rights', 'The permissions that roles and users can be given', 'fa-key'],
		'view-roles': ['Roles', 'Groups of rights shared by staff with the same job', 'fa-briefcase'],
		'add-role': ['Add role', 'Name the role and choose its rights', 'fa-briefcase'],
		'view-section': ['Sections', 'Departments and teams', 'fa-sitemap'],
		'add-section': ['Add section', 'Create a department or team', 'fa-sitemap'],
		'view-faq': ['FAQ', 'Questions and answers shown to app users', 'fa-question-circle']
	};
	var page = pages[root.data('page')];
	if (!page) { return; }
	var wrap = root.find('.wrapper').first();
	var head = $('<div class="um-head"><div class="um-title"><i class="fa ' + page[2] + '"></i><div><h1></h1><p></p></div></div><div class="um-actions"></div></div>');
	head.find('h1').text(page[0]);
	head.find('p').text(page[1]);
	wrap.prepend(head);

	/* A page may name its own screen and supply the header button. */
	wrap.find('.um-page-title').each(function () { head.find('h1').text($(this).data('title')); });
	wrap.find('.um-head-action').appendTo(head.find('.um-actions'));

	/* Spacer markup left over from the old layout. */
	wrap.find('br, p').filter(function () { var e = $(this); return !e.closest('form, table').length && !e.children().length && !$.trim(e.text()); }).hide();

	/* The "Add ..." button belongs in the page header. */
	wrap.find('button.btn').filter(function () { return /^\s*add (user|role|section)\s*$/i.test($(this).text()); }).first().each(function () {
		var b = $(this), form = b.closest('form'), column = b.parent('[class*="col-"]');
		if (form.length) {
			/* Keep it submitting its own form from outside it. */
			if (!form.attr('id')) { form.attr('id', 'um-add-form'); }
			b.attr('form', form.attr('id'));
		}
		b.prepend('<i class="fa fa-plus"></i> ').appendTo(head.find('.um-actions'));
		if (!column.children().length) { column.remove(); }
	});

	/* Edit screens: name the page after the task and put Back in the header. */
	wrap.find('h4').filter(function () { return /^\s*(edit|set|assign)\b/i.test($(this).text()) && !/set rights\s*$/i.test($(this).text()); }).first().each(function () {
		head.find('h1').text($.trim($(this).text()));
		$(this).hide();
	});
	wrap.find('button').filter(function () { return $.trim($(this).text()) === 'Back'; }).first().each(function () {
		var b = $(this), column = b.parent('[class*="col-"]');
		b.removeClass('btn-primary').addClass('btn-default').prepend('<i class="fa fa-arrow-left"></i> ').appendTo(head.find('.um-actions'));
		if (!column.children().length) { column.remove(); }
	});

	/* Permission checkboxes become a grid of tiles with a select-all per group. */
	wrap.find('form.cmxform .form-group').filter(function () { return $(this).children('.form-group').find('input[type=checkbox]').length > 0; }).each(function () {
		var group = $(this).removeAttr('style').addClass('um-perms um-wide');
		group.children('.form-group').each(function () {
			var box = $(this).find('input[type=checkbox]').first();
			$(this).addClass('um-perm').find('label').attr('for', box.attr('id'));
		});
		var title = group.prev('.form-group');
		if (!title.length || title.find('input').length) { return; }
		title.addClass('um-group um-wide');
		var all = $('<button type="button" class="um-all">Select all</button>').appendTo(title);
		var boxes = group.find('input[type=checkbox]');
		var sync = function () { all.text(boxes.filter(':not(:checked)').length ? 'Select all' : 'Clear all'); };
		all.on('click', function () {
			var on = boxes.filter(':not(:checked)').length > 0;
			boxes.not(':disabled').prop('checked', on).trigger('change');
		});
		boxes.on('change', sync);
		sync();
	});

	/* "De-activate" sat beside "Deactivate"; the first only suspends sign-in. */
	wrap.find('td button').filter(function () { return $.trim($(this).text()) === 'De-activate'; }).text('Suspend');
	/* Long fields take the full row. */
	wrap.find('form.cmxform .form-group').each(function () {
		var g = $(this);
		if (g.find('textarea, button, table, input[type=submit]').length || g.find('input[type=checkbox]').length > 1) { g.addClass('um-wide'); }
	});

	wrap.find('table.table').each(function () {
		var table = $(this), rows = table.find('tbody > tr');
		if (table.closest('form.cmxform').length) { return; }
		var headers = table.find('thead th').map(function () { return $.trim($(this).text()).toLowerCase(); }).get();
		var actionAt = headers.indexOf('action'), nameAt = headers.indexOf('names');
		rows.each(function () {
			var cells = $(this).children('td');
			if (actionAt > -1 && cells.eq(actionAt).find('a, button').length) {
				var cell = cells.eq(actionAt).addClass('um-acts');
				/* Drop the "|" separators, wherever the template put them. */
				cell.find('*').addBack().contents().filter(function () { return this.nodeType === 3 && /^[\s| ]+$/.test(this.nodeValue) && this.nodeValue.indexOf('|') > -1; }).remove();
				cell.find('a, button').each(function () { if (/delete|deactivate|de-activate|remove/i.test($(this).text())) { $(this).addClass('um-danger'); } });
			}
			if (nameAt > -1) {
				var td = cells.eq(nameAt), name = $.trim(td.text());
				if (name) {
					var initials = $.map(name.split(/\s+/).slice(0, 2), function (w) { return w.charAt(0).toUpperCase(); }).join('');
					td.contents().wrapAll('<div class="um-person"><span></span></div>');
					td.find('.um-person').prepend($('<span class="um-avatar"></span>').text(initials));
				}
			}
		});

		var tools = $('<div class="um-tools"><div class="um-search"><i class="fa fa-search"></i><input type="search" placeholder="Filter this list" aria-label="Filter this list"></div><span class="um-count"></span></div>');
		var box = $('<div class="um-scroll"></div>');
		var none = $('<div class="um-none">No matching rows.</div>').hide();
		table.before(tools).before(box);
		box.append(table).append(none);
		table.closest('.panel-body').addClass('um-list');
		var count = function (n) { tools.find('.um-count').text(n + (n === 1 ? ' record' : ' records')); };
		count(rows.length);
		tools.find('input').on('input', function () {
			var q = $.trim(this.value).toLowerCase(), shown = 0;
			rows.each(function () {
				var hit = $(this).text().toLowerCase().indexOf(q) > -1;
				$(this).toggle(hit);
				if (hit) { shown++; }
			});
			none.toggle(shown === 0 && rows.length > 0);
			count(shown);
		}).on('keydown', function (e) { if (e.which === 13) { e.preventDefault(); } });
	});

	/* The old "Title (5)" headings above lists repeat the new header and count. */
	wrap.find('h4').filter(function () { return /^\s*(user|users|roles\s+\(\d+\)|sections\s+\(\d+\)|set rights|\d+\s+entries)\s*$/i.test($(this).text()); }).hide();
});
